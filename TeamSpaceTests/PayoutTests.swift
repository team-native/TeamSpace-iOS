import XCTest
@testable import TeamSpace

/// Founder 지급 요청 (/payout-requests) — FA 가 보내고 Founder 가 확인 · 지급 · 보류해요.
@MainActor
final class PayoutTests: XCTestCase {
    private let fa = AuthUser(id: 5, name: "이시우", roles: [.fa])
    private let founder = AuthUser(id: 9, name: "김대표", roles: [.founder])
    private let member = AuthUser(id: 1, name: "옥물결", roles: [.member])

    /// 같은 Mock 서버를 FA · Founder 가 번갈아 쓰도록 토큰만 바꿔요.
    private final class Server {
        let transport = MockTransport(latencyNanoseconds: 0)

        func container(token: String?) -> DIContainer {
            let tokenStorage = InMemoryTokenStorage()
            if let token { try? tokenStorage.save(AuthToken(accessToken: token, refreshToken: "r"), persistent: false) }
            let client = APIClient(baseURL: MockTransport.baseURL, transport: transport, tokenStorage: tokenStorage)
            return DIContainer(apiClient: client, tokenStorage: tokenStorage)
        }
    }

    func testDecodesServerPayout() throws {
        let json = #"""
        {"id":12,"code":"PAY-2026-012","approvalId":"34","approvalTitle":"Moil 테스트 기기 구매","title":"Moil 테스트 기기 구매","amount":"420,000",
         "purpose":"다음 스프린트","payee":"홍길동","bankName":"카카오뱅크","accountHolder":"홍길동","accountNumber":"3333011234567","dueDate":"2026-12-23",
         "memo":"","files":[{"id":"u1","url":"/uploads/u1","filename":"견적서.pdf","size":120000}],"status":"확인함",
         "requestedBy":"김민준","requestedAt":"2026-12-21T09:10:00+09:00","readBy":"김대표","readAt":"2026-12-21T10:00:00+09:00",
         "paidBy":null,"paidAt":null,"paidAmount":null,"paidNote":null,"paidFiles":[],"holdReason":null,"heldAt":null,"canceledAt":null}
        """#
        let payout = try JSONCoder.makeDecoder().decode(ServerPayoutDTO.self, from: Data(json.utf8)).toEntity()
        XCTAssertEqual(payout.id, "12")
        XCTAssertEqual(payout.amount, 420_000)
        XCTAssertEqual(payout.status, .read)
        XCTAssertNil(payout.paidAmount)
        XCTAssertEqual(payout.paidAt, "")
        XCTAssertNotNil(payout.readAt)
        XCTAssertEqual(payout.files.first?.fileId, "u1")
        XCTAssertTrue(payout.status.isOpen)
    }

    func testCreateRequestBody() throws {
        var draft = PayoutDraft(approvalId: "13", title: "단말 대여", amount: 80_000, purpose: "테스트", payee: "김민규", accountHolder: "김민규",
                                dueDate: try XCTUnwrap(PayoutDay.date("2026-12-31")))
        XCTAssertFalse(draft.isReady, "은행 · 계좌번호가 비어 있어요")
        draft.bankName = "토스뱅크"
        draft.accountNumber = "1000123"
        draft.fileIds = ["9"]
        XCTAssertTrue(draft.isReady)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(ServerPayoutCreateRequestDTO(draft))) as? [String: Any])
        XCTAssertEqual(body["approvalId"] as? String, "13")
        XCTAssertEqual(body["dueDate"] as? String, "2026-12-31")
        XCTAssertEqual(body["bankName"] as? String, "토스뱅크")
        XCTAssertEqual(body["files"] as? [String], ["9"])
    }

    func testListSummaryForFA() async throws {
        let viewModel = Server().container(token: MockTransport.faToken).makePayoutListViewModel(user: fa)
        await viewModel.load()
        XCTAssertEqual(viewModel.shown.map(\.code), ["PAY-2026-002", "PAY-2026-001"], "최신순")
        XCTAssertEqual(viewModel.openCount, 1)
        XCTAssertEqual(viewModel.openAmount, 120_000)
        XCTAssertFalse(viewModel.isFounder)
        viewModel.filter = .paid
        XCTAssertEqual(viewModel.shown.map(\.id), ["1"])
        XCTAssertEqual(viewModel.count(nil), 2)
    }

    func testMemberCannotSeePayouts() async {
        let viewModel = Server().container(token: nil).makePayoutListViewModel(user: member)
        await viewModel.load()
        guard case .forbidden = viewModel.state else { return XCTFail("구성원은 볼 수 없어요") }
    }

    func testFounderOpenMarksReadThenPays() async throws {
        let viewModel = Server().container(token: MockTransport.founderToken).makePayoutDetailViewModel(payoutId: "2", user: founder)
        await viewModel.load()
        XCTAssertEqual(viewModel.payout?.status, .read, "Founder 가 열면 확인함으로 바뀌어요")
        XCTAssertEqual(viewModel.payout?.readBy, "김대표")
        XCTAssertTrue(viewModel.canHandle)
        XCTAssertFalse(viewModel.canCancel, "취소는 FA · Admin")

        viewModel.open(.paid)
        XCTAssertEqual(viewModel.paidAmount, 120_000, "요청 금액을 미리 채워요")
        viewModel.paidNote = "이체 완료"
        await viewModel.submit(.paid)
        XCTAssertEqual(viewModel.payout?.status, .paid)
        XCTAssertEqual(viewModel.payout?.paidNote, "이체 완료")
        XCTAssertNil(viewModel.sheet)
        XCTAssertEqual(viewModel.toastMessage, "지급 완료로 처리했어요.")
        XCTAssertFalse(viewModel.canHandle)
    }

    func testHoldNeedsReasonAndResume() async throws {
        let viewModel = Server().container(token: MockTransport.founderToken).makePayoutDetailViewModel(payoutId: "2", user: founder)
        await viewModel.load()
        viewModel.open(.hold)
        await viewModel.submit(.hold)
        XCTAssertEqual(viewModel.errorMessage, "보류 사유를 적어 주세요.")
        XCTAssertEqual(viewModel.payout?.status, .read)

        viewModel.reasonText = "증빙 확인 필요"
        await viewModel.submit(.hold)
        XCTAssertEqual(viewModel.payout?.status, .held)
        XCTAssertEqual(viewModel.payout?.holdReason, "증빙 확인 필요")
        XCTAssertTrue(viewModel.canResume)

        await viewModel.resume()
        XCTAssertEqual(viewModel.payout?.status, .read)
    }

    func testFACancelsAndCannotPay() async throws {
        let viewModel = Server().container(token: MockTransport.faToken).makePayoutDetailViewModel(payoutId: "2", user: fa)
        await viewModel.load()
        XCTAssertEqual(viewModel.payout?.status, .waiting, "FA 가 열어도 확인함이 되지 않아요")
        XCTAssertFalse(viewModel.canHandle)
        XCTAssertTrue(viewModel.canCancel)
        viewModel.open(.cancel)
        await viewModel.submit(.cancel)
        XCTAssertEqual(viewModel.payout?.status, .canceled)
        XCTAssertFalse(viewModel.canCancel)
    }

    func testApprovedExpenseShowsSendCardAndCreates() async throws {
        let server = Server()
        let container = server.container(token: MockTransport.faToken)
        let detail = container.makeApprovalDetailViewModel(documentId: 13, user: fa)
        await detail.load()
        XCTAssertTrue(detail.isPayoutTarget)
        XCTAssertEqual(detail.payoutState, .notSent)

        let approval = try XCTUnwrap(detail.detail)
        let compose = container.makePayoutComposeViewModel(approval: approval)
        XCTAssertEqual(compose.title, "BRIDGE 테스트 단말 대여")
        XCTAssertEqual(compose.amount, 80_000)
        XCTAssertEqual(compose.payee, "김민규")
        XCTAssertFalse(compose.canSend, "은행 · 계좌번호를 채워야 해요")
        compose.bankName = "토스뱅크"
        compose.accountNumber = "100012345"
        compose.purpose = "테스트 단말 대여비"
        await compose.send()
        let sent = try XCTUnwrap(compose.sent)
        XCTAssertEqual(sent.status, .waiting)
        XCTAssertEqual(sent.approvalId, "13")

        detail.payoutSent(sent)
        XCTAssertEqual(detail.payoutState, .sent(sent))
        XCTAssertEqual(detail.toastMessage, "Founder에게 지급 요청을 보냈어요.")

        // 같은 결재로 다시 보내면 서버가 409
        let again = container.makePayoutComposeViewModel(approval: approval)
        again.bankName = "토스뱅크"
        again.accountNumber = "100012345"
        again.purpose = "중복"
        await again.send()
        XCTAssertNil(again.sent)
        XCTAssertEqual(again.errorMessage, "해당 결재의 취소되지 않은 지급 요청이 이미 있습니다.")

        let reloaded = container.makeApprovalDetailViewModel(documentId: 13, user: fa)
        await reloaded.load()
        guard case .sent(let found) = reloaded.payoutState else { return XCTFail("보낸 요청을 다시 찾아요") }
        XCTAssertEqual(found.id, sent.id)
    }

    func testPayoutCardOnlyForFAOnApprovedExpense() async {
        let server = Server()
        let pending = server.container(token: MockTransport.faToken).makeApprovalDetailViewModel(documentId: 12, user: fa)
        await pending.load()
        XCTAssertFalse(pending.isPayoutTarget, "아직 승인 전")
        XCTAssertEqual(pending.payoutState, .unknown)

        let asMember = server.container(token: nil).makeApprovalDetailViewModel(documentId: 13, user: member)
        await asMember.load()
        XCTAssertFalse(asMember.isPayoutTarget, "FA · Admin 만 보내요")
    }

    func testComposeUploadsNewProofWithApprovalFiles() async throws {
        let server = Server()
        let container = server.container(token: MockTransport.faToken)
        let detail = container.makeApprovalDetailViewModel(documentId: 13, user: fa)
        await detail.load()
        let compose = container.makePayoutComposeViewModel(approval: try XCTUnwrap(detail.detail))
        let carried = compose.files.files.count
        await compose.files.add(fileName: "세금계산서.pdf", data: Data("%PDF-1.4 bill".utf8))
        XCTAssertEqual(compose.files.files.count, carried + 1)
        XCTAssertEqual(compose.files.files.last?.name, "세금계산서.pdf")
        XCTAssertFalse(compose.files.isUploading)

        compose.bankName = "토스뱅크"
        compose.accountNumber = "100012345"
        compose.purpose = "단말 대여"
        await compose.send()
        let sent = try XCTUnwrap(compose.sent)
        XCTAssertEqual(sent.files.map(\.name).last, "세금계산서.pdf", "올린 증빙이 지급 요청에 붙어요")
        XCTAssertEqual(sent.files.count, carried + 1)
    }

    func testRemovedProofIsNotSent() async throws {
        let container = Server().container(token: MockTransport.faToken)
        let detail = container.makeApprovalDetailViewModel(documentId: 13, user: fa)
        await detail.load()
        let compose = container.makePayoutComposeViewModel(approval: try XCTUnwrap(detail.detail))
        await compose.files.add(fileName: "a.png", data: MockUploadStore.samplePhoto)
        compose.files.files.forEach(compose.files.remove)
        XCTAssertTrue(compose.draft.fileIds.isEmpty)
    }

    func testUploadRejectsTooLargeFile() async {
        let uploader = PayoutFileUploader(uploadFileUseCase: UploadFileUseCase(uploadRepository: UploadRepositoryImpl(
            client: APIClient(baseURL: MockTransport.baseURL, transport: MockTransport(latencyNanoseconds: 0), tokenStorage: InMemoryTokenStorage())
        )))
        await uploader.add(fileName: "큰파일.pdf", data: Data(count: UploadFileUseCase.maxBytes + 1))
        XCTAssertTrue(uploader.files.isEmpty)
        XCTAssertEqual(uploader.errorMessage, "큰파일.pdf: 10MB 이하 파일만 올릴 수 있어요.")
    }

    func testFounderAttachesTransferReceiptWhenPaying() async throws {
        let viewModel = Server().container(token: MockTransport.founderToken).makePayoutDetailViewModel(payoutId: "2", user: founder)
        await viewModel.load()
        viewModel.open(.paid)
        await viewModel.paidFiles.add(fileName: "이체확인증.png", data: MockUploadStore.samplePhoto)
        await viewModel.submit(.paid)
        XCTAssertEqual(viewModel.payout?.status, .paid)
        XCTAssertEqual(viewModel.payout?.paidFiles.map(\.name), ["이체확인증.png"])
        XCTAssertNotNil(viewModel.payout?.paidFiles.first?.fileId)

        viewModel.open(.paid)
        XCTAssertTrue(viewModel.paidFiles.files.isEmpty, "시트를 다시 열면 새로 받아요")
    }

    func testNotificationOpensPayoutDetail() {
        XCTAssertEqual(NotificationType.finance.targetRoute(deepLink: "/payouts/12"), .payoutDetail(id: "12"))
        XCTAssertEqual(NotificationType.finance.targetRoute(deepLink: "/payouts"), .payouts)
        XCTAssertEqual(NotificationResponseDTO.appPath("/inhouse/payouts/12"), "/payouts/12")
    }

    func testNotificationDropsMessageSameAsTitle() throws {
        let json = #"[{"id":1,"kind":"재정","title":"지급이 완료됐어요","message":"지급이 완료됐어요","href":"/inhouse/payouts/1"},{"id":2,"kind":"재정","title":"지급 요청","message":"증빙을 확인해 주세요","href":"/inhouse/payouts/2"}]"#
        let items = try JSONDecoder().decode([NotificationResponseDTO].self, from: Data(json.utf8))
        XCTAssertNil(items[0].message, "제목과 같은 본문은 보여주지 않아요")
        XCTAssertEqual(items[1].message, "증빙을 확인해 주세요")
    }
}
