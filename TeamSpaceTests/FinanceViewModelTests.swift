import XCTest
@testable import TeamSpace

@MainActor
final class FinanceViewModelTests: XCTestCase {
    private func makeViewModel(roles: [UserRole] = [.member], now: Date = Date()) -> FinanceViewModel {
        let tokenStorage = InMemoryTokenStorage()
        // 서버처럼 재정 API 는 재정 권한(FA)이 있어야 열려요.
        try? tokenStorage.save(AuthToken(accessToken: MockTransport.faToken, refreshToken: "r"), persistent: false)
        let client = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: tokenStorage
        )
        return FinanceViewModel(
            user: AuthUser(id: 1, name: "옥물결", roles: roles),
            fetchFinanceOverviewUseCase: DIContainer(apiClient: client, tokenStorage: tokenStorage).fetchFinanceOverviewUseCase,
            now: now
        )
    }

    func testOverviewReadsServerSummary() async throws {
        let viewModel = makeViewModel(now: Date())

        await viewModel.load()

        let overview = try XCTUnwrap(viewModel.state.value)
        XCTAssertEqual(overview.collectedAmount, 7_260_000, "summary.monthlyRevenue")
        XCTAssertEqual(overview.expense.amount, 3_480_000, "summary.monthlyExpense")
        XCTAssertEqual(overview.pools.map(\.kind), [.operation, .reserve], "배당풀은 운영풀에 합쳐요")
        XCTAssertEqual(overview.pools.map(\.amount), [6_230_000, 2_670_000])
        XCTAssertEqual(overview.pools.map(\.ratio), [70, 30])
        XCTAssertNil(overview.surplus, "서버가 아직 잉여금을 안 줘요")
        XCTAssertEqual(overview.availableAmount, 3_560_000)
        XCTAssertFalse(overview.isDemo)
        XCTAssertEqual(overview.changeRate, 20, "지난달 6,050,000 → 7,260,000")
    }

    func testSelectingAnotherMonthUsesServerFlow() async throws {
        let viewModel = makeViewModel(now: Date())
        await viewModel.load()
        let previous = try XCTUnwrap(Calendar.current.date(byAdding: .month, value: -1, to: Calendar.current.startOfMonth(for: Date())))

        await viewModel.selectMonth(previous)

        XCTAssertFalse(viewModel.isPeriodPickerPresented)
        XCTAssertEqual(viewModel.state.value?.collectedAmount, 6_050_000, "지난 달은 서버 flow 의 수입")
    }

    func testPermissionNoticeByRole() {
        XCTAssertEqual(makeViewModel(roles: [.member]).permissionNotice, "재정 정보는 권한별로 공개 범위가 달라요 · 내 권한: 구성원")
        XCTAssertFalse(makeViewModel(roles: [.member]).canViewDetail)
        XCTAssertTrue(makeViewModel(roles: [.fa]).canViewDetail)
    }

    func testSurplusIsReadWhenServerSendsIt() throws {
        let json = #"{"demo":false,"summary":{"available":100,"monthlyRevenue":0,"monthlyExpense":0,"externalReceipts":0,"reserveBalance":0,"surplus":"1,250,000"},"pools":[],"flow":[]}"#
        let dto = try JSONCoder.makeDecoder().decode(ServerFinanceSummaryDTO.self, from: Data(json.utf8))
        XCTAssertEqual(dto.toOverview(month: Date(), now: Date()).surplus, 1_250_000)
    }

    func testPermissionEnum() {
        let member = AuthUser(id: 1, name: "구성원", roles: [.member])
        let pm = AuthUser(id: 2, name: "PM", roles: [.member, .pm])
        XCTAssertFalse(member.can(.viewFinanceSummary), "재정은 FA · Admin 만 (웹 #141)")
        XCTAssertFalse(AuthUser(id: 3, name: "리더", roles: [.leader]).can(.viewFinanceDetail))
        XCTAssertTrue(AuthUser(id: 4, name: "FA", roles: [.fa]).can(.viewFinanceSummary))
        XCTAssertTrue(AuthUser(id: 5, name: "관리자", roles: [.admin]).can(.viewFinanceDetail))
        XCTAssertEqual(MainTab.visible(for: member), [.home, .community, .documents, .workspace])
        XCTAssertEqual(MainTab.visible(for: AuthUser(id: 4, name: "FA", roles: [.fa])), MainTab.allCases)
        XCTAssertFalse(member.can(.approveDocument))
        XCTAssertTrue(pm.can(.manageProject))
        XCTAssertFalse(pm.can(.viewFinanceDetail))
    }
}
