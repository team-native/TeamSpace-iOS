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
        XCTAssertEqual(overview.collectedAmount, 23_000_000, "summary.externalReceipts (웹과 같음)")
        XCTAssertEqual(overview.income.amount, 7_260_000, "이번 달 들어온 돈은 summary.monthlyRevenue")
        XCTAssertEqual(overview.expense.amount, 3_480_000, "summary.monthlyExpense")
        XCTAssertEqual(overview.pools.map(\.kind), [.operation, .reserve], "배당풀은 운영풀에 합쳐요")
        XCTAssertEqual(overview.pools.map(\.amount), [6_230_000, 2_670_000])
        XCTAssertEqual(overview.pools.map(\.ratio), [70, 30])
        XCTAssertEqual(overview.availableAmount, 3_560_000, "surplus 가 없으면 summary.available")
        XCTAssertFalse(overview.isDemo)
        XCTAssertEqual(overview.changeRate, 20, "지난달 6,050,000 → 7,260,000")
    }

    func testSelectingAnotherMonthUsesServerFlow() async throws {
        let viewModel = makeViewModel(now: Date())
        await viewModel.load()
        let previous = try XCTUnwrap(Calendar.current.date(byAdding: .month, value: -1, to: Calendar.current.startOfMonth(for: Date())))

        await viewModel.selectMonth(previous)

        XCTAssertFalse(viewModel.isPeriodPickerPresented)
        XCTAssertEqual(viewModel.state.value?.income.amount, 6_050_000, "지난 달은 서버 flow 의 수입")
    }

    func testPermissionNoticeByRole() {
        XCTAssertEqual(makeViewModel(roles: [.member]).permissionNotice, "재정 정보는 권한별로 공개 범위가 달라요 · 내 권한: 구성원")
        XCTAssertFalse(makeViewModel(roles: [.member]).canViewDetail)
        XCTAssertTrue(makeViewModel(roles: [.fa]).canViewDetail)
    }

    func testSurplusBecomesOperationPoolBalance() throws {
        let json = #"""
        {"demo":false,"summary":{"available":3000000,"monthlyRevenue":0,"monthlyExpense":0,"externalReceipts":0,"reserveBalance":900000,"surplus":"1,250,000"},
         "pools":[{"id":"operation","amount":3000000,"ratio":60},{"id":"reserve","amount":900000,"ratio":30},{"id":"dividend","amount":200000,"ratio":10}],"flow":[]}
        """#
        let dto = try JSONCoder.makeDecoder().decode(ServerFinanceSummaryDTO.self, from: Data(json.utf8))
        let overview = dto.toOverview(month: Date(), now: Date())
        XCTAssertEqual(overview.availableAmount, 1_250_000, "웹처럼 지출을 뺀 운영풀 잔액")
        XCTAssertEqual(overview.pools.map(\.amount), [1_250_000, 900_000], "운영풀은 surplus, 배당풀은 합친 뒤 덮어써요")
        XCTAssertEqual(overview.pools.map(\.ratio), [70, 30])
        let home = dto.toHomeFinance()
        XCTAssertEqual(home.availableAmount, 1_250_000, "홈 재정 카드도 같은 금액")
        XCTAssertEqual(home.holdingAmount, 2_150_000)
    }

    func testHomeTrendSkipsUpcomingMonths() throws {
        let json = #"""
        {"demo":false,"summary":{"available":0,"monthlyRevenue":3000000,"monthlyExpense":0,"externalReceipts":0},
         "pools":[],"flow":[{"month":"2026-11","income":1000000,"expense":0},{"month":"2026-12","income":3000000,"expense":0},{"month":"2027-01","income":0,"expense":600000}]}
        """#
        let dto = try JSONCoder.makeDecoder().decode(ServerFinanceSummaryDTO.self, from: Data(json.utf8))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 30)))
        let home = dto.toHomeFinance(now: now, calendar: calendar)
        XCTAssertEqual(home.trend, [1_000_000, 3_000_000], "다가올 1월은 홈 그래프에서 빼요")
    }

    func testSparklineDrawsSingleMonth() {
        let points = SparklineView.points([3_388_301], in: CGSize(width: 300, height: 80))
        XCTAssertEqual(points, [CGPoint(x: 0, y: 40), CGPoint(x: 300, y: 40)], "한 달만 있어도 선이 보여요")
        XCTAssertTrue(SparklineView.points([], in: CGSize(width: 300, height: 80)).isEmpty)
    }

    func testPermissionEnum() {
        let member = AuthUser(id: 1, name: "구성원", roles: [.member])
        let pm = AuthUser(id: 2, name: "PM", roles: [.member, .pm])
        XCTAssertTrue(member.can(.viewFinanceSummary), "재무 열람은 모두 (웹 #159)")
        XCTAssertFalse(member.can(.viewFinanceDetail))
        XCTAssertFalse(AuthUser(id: 3, name: "리더", roles: [.leader]).can(.viewFinanceDetail))
        XCTAssertTrue(AuthUser(id: 4, name: "FA", roles: [.fa]).can(.viewFinanceSummary))
        XCTAssertTrue(AuthUser(id: 5, name: "관리자", roles: [.admin]).can(.viewFinanceDetail))
        XCTAssertEqual(MainTab.visible(for: member), MainTab.allCases, "재무 탭도 모두에게 보여요")
        let founder = AuthUser(id: 6, name: "Founder", roles: [.founder])
        XCTAssertTrue(founder.can(.viewPayouts))
        XCTAssertTrue(founder.can(.handlePayout))
        XCTAssertFalse(founder.can(.requestPayout))
        XCTAssertTrue(AuthUser(id: 4, name: "FA", roles: [.fa]).can(.requestPayout))
        XCTAssertFalse(AuthUser(id: 4, name: "FA", roles: [.fa]).can(.handlePayout))
        XCTAssertFalse(member.can(.viewPayouts))
        XCTAssertEqual(MainTab.visible(for: AuthUser(id: 4, name: "FA", roles: [.fa])), MainTab.allCases)
        XCTAssertFalse(member.can(.approveDocument))
        XCTAssertTrue(pm.can(.manageProject))
        XCTAssertFalse(pm.can(.viewFinanceDetail))
    }
}
