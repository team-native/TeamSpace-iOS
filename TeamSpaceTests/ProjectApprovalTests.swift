import XCTest
@testable import TeamSpace

/// 08-7 프로젝트 승인 요청 — 결재 kind "프로젝트 승인" (백엔드 #30, 웹 #110)
@MainActor
final class ProjectApprovalTests: XCTestCase {
    private func makeContainer() -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: tokenStorage
        )
        return DIContainer(apiClient: client, tokenStorage: tokenStorage)
    }

    func testRequestBodyMatchesServer() throws {
        let viewModel = makeContainer().makeProjectApprovalViewModel()
        XCTAssertFalse(viewModel.canSubmit)
        viewModel.track = .nativeLab
        viewModel.name = " Book-on V2 "
        viewModel.summary = "독서 기록 앱 2차 개발"
        viewModel.period = "2026.12 ~ 2027.02"
        viewModel.members = "김민준(PM), 이수은(Backend)"
        XCTAssertTrue(viewModel.canSubmit)

        let body = ServerApprovalCreateRequestDTO(viewModel.draft, submit: true)
        XCTAssertEqual(body.kind, "프로젝트 승인")
        XCTAssertEqual(body.type, "NativeLab", "서버는 Native · NativeLab 만 받아요")
        XCTAssertEqual(body.title, "Book-on V2")
        XCTAssertEqual(body.period, "2026.12 ~ 2027.02")
        XCTAssertEqual(body.amount, 0)
        XCTAssertEqual(body.reason, "독서 기록 앱 2차 개발\n\n함께할 사람: 김민준(PM), 이수은(Backend)", "웹과 같은 형식")
    }

    func testSubmitThenResumeDraft() async throws {
        let container = makeContainer()
        let viewModel = container.makeProjectApprovalViewModel()
        viewModel.name = "MoSS 2"
        viewModel.summary = "모바일 서비스 개편"
        viewModel.members = "최하은(PM)"

        let result = await viewModel.submit()
        let submitted = try XCTUnwrap(result)
        let detail = try await container.fetchApprovalDetailUseCase.execute(documentId: submitted.documentId)
        XCTAssertEqual(detail.item.kind, .projectApproval)
        XCTAssertEqual(detail.item.kind.composeKind, .projectApproval)
        XCTAssertEqual(detail.fieldValue("구분"), "Native")

        let edit = container.makeProjectApprovalViewModel()
        edit.prefill(from: detail)
        XCTAssertEqual(edit.name, "MoSS 2")
        XCTAssertEqual(edit.summary, "모바일 서비스 개편")
        XCTAssertEqual(edit.members, "최하은(PM)")
        XCTAssertEqual(edit.track, .native)
    }

    func testServerKindDecoding() throws {
        let json = #"{"id":"31","kind":"프로젝트 승인","type":"NativeLab","title":"Book-on V2","status":"검토 중","period":"2026.12 ~ 2027.02","reason":"r","line":[]}"#
        let item = try JSONCoder.makeDecoder().decode(ServerApprovalDTO.self, from: Data(json.utf8)).toDetail(viewerId: 1)
        XCTAssertEqual(item.item.kind, .projectApproval)
        XCTAssertEqual(item.fields.map(\.title), ["구분", "기간"])
    }
}
