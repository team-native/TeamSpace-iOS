import XCTest
@testable import TeamSpace

/// 은행 거래 확인 · 반영 (/finance/bank-imports · /finance/bank-import-commits)
@MainActor
final class BankImportTests: XCTestCase {
    private let fa = AuthUser(id: 5, name: "이시우", roles: [.fa, .pm])
    private let admin = AuthUser(id: 3, name: "관리자", roles: [.admin])
    private let leader = AuthUser(id: 2, name: "김민준", roles: [.leader])

    private func makeContainer() -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: tokenStorage
        )
        return DIContainer(apiClient: client, tokenStorage: tokenStorage)
    }

    func testListGroupsByStatus() async throws {
        let viewModel = makeContainer().makeBankImportViewModel(user: fa)
        await viewModel.load()
        XCTAssertEqual(viewModel.filter, .open)
        XCTAssertEqual(viewModel.items.map(\.id), ["105", "104", "103"], "최근 거래가 먼저")
        XCTAssertEqual(viewModel.count(.confirmed), 0)
        XCTAssertEqual(viewModel.count(.done), 2)
        XCTAssertFalse(viewModel.canCommit)

        let inbound = try XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(inbound.direction, .inbound)
        XCTAssertEqual(inbound.amountText, "+3,000,000원")
        XCTAssertEqual(inbound.matchText, "연결: Green Note · (주)그린랩")
        XCTAssertTrue(inbound.canConfirm)
        let unmatched = try XCTUnwrap(viewModel.items.last)
        XCTAssertTrue(unmatched.canConfirm, "계약 없는 입금도 확인해요 (기타 입금)")
        XCTAssertEqual(unmatched.matchText, "연결된 수주 계약 없음")

        viewModel.filter = .done
        let committed = try XCTUnwrap(viewModel.items.first { $0.status == .committed })
        XCTAssertEqual(committed.committedBy, "양지우")
        XCTAssertNotNil(committed.committedAt)
    }

    func testConfirmCommitsRightAway() async throws {
        let container = makeContainer()
        let viewModel = container.makeBankImportViewModel(user: admin)
        await viewModel.load()

        await viewModel.review(try XCTUnwrap(viewModel.items.first { $0.id == "105" }), .confirm)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.toastMessage, "입금 3,000,000원을 재정에 반영했어요 (수금)")

        await viewModel.review(try XCTUnwrap(viewModel.items.first { $0.id == "104" }), .confirm)
        XCTAssertEqual(viewModel.toastMessage, "출금 54,000원을 재정에 반영했어요 (지출)")

        // 계약 없는 입금은 기타 입금으로 반영돼요.
        await viewModel.review(try XCTUnwrap(viewModel.items.first { $0.id == "103" }), .confirm)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.toastMessage, "입금 120,000원을 재정에 반영했어요")

        XCTAssertEqual(viewModel.count(.open), 0)
        XCTAssertEqual(viewModel.count(.confirmed), 0, "확인하면 반영 대기에 남지 않아요")
        XCTAssertEqual(viewModel.count(.done), 5)
        XCTAssertFalse(viewModel.canCommit)
    }

    func testCommitResultCountsOtherIncome() async throws {
        let repository = BankImportRepositoryImpl(client: APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: InMemoryTokenStorage()
        ))
        _ = try await repository.review(id: "103", confirm: true, exclude: false, matchedProject: nil)
        let result = try await repository.commit(rowIds: ["103"])
        XCTAssertEqual(result, BankImportCommitResult(committedCount: 1, receiptCount: 0, expenseCount: 0, incomeCount: 1))
    }

    func testUnconfirmMovesBack() async throws {
        let repository = BankImportRepositoryImpl(client: APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: InMemoryTokenStorage()
        ))
        let useCase = ReviewBankImportUseCase(bankImportRepository: repository)
        let rows = try await repository.fetchImports()
        let outbound = try XCTUnwrap(rows.first { $0.id == "104" })
        let confirmed = try await useCase.execute(outbound, action: .confirm, user: fa)
        XCTAssertEqual(confirmed.status, .confirmed)
        let back = try await useCase.execute(confirmed, action: .unconfirm, user: fa)
        XCTAssertEqual(back.status, .needsReview)
    }

    func testRulesAndErrors() async throws {
        let viewModel = makeContainer().makeBankImportViewModel(user: fa)
        await viewModel.load()
        viewModel.filter = .done
        let committed = try XCTUnwrap(viewModel.items.first { $0.status == .committed })
        await viewModel.review(committed, .unconfirm)
        XCTAssertEqual(viewModel.errorMessage, "이미 재정에 반영된 거래예요.")

        let repository = BankImportRepositoryImpl(client: APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: InMemoryTokenStorage()
        ))
        do {
            _ = try await CommitBankImportsUseCase(bankImportRepository: repository).execute(viewModel.items, user: fa)
            XCTFail("확인 완료 거래가 없으면 못 보내요")
        } catch {
            XCTAssertEqual(error.userMessage, "반영할 확인 완료 거래가 없어요.")
        }
        do {
            _ = try await repository.commit(rowIds: ["104"])
            XCTFail("확인 안 한 거래는 서버가 막아요")
        } catch {
            XCTAssertEqual(error.userMessage, "선택한 거래 중 확인되지 않았거나 이미 반영된 항목이 있습니다.")
        }
    }

    func testOnlyFinanceAdminsCanManage() async {
        XCTAssertTrue(fa.can(.manageBankImports))
        XCTAssertTrue(admin.can(.manageBankImports))
        XCTAssertFalse(leader.can(.manageBankImports), "Leader 는 볼 수만 있어요 (서버 FA · Admin)")
        let viewModel = makeContainer().makeBankImportViewModel(user: leader)
        await viewModel.load()
        guard case .forbidden = viewModel.state else { return XCTFail("FA · Admin 만 볼 수 있어요") }
    }
}
