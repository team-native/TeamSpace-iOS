import XCTest
@testable import TeamSpace

/// 02-1 홈 일별 수금 (웹 #161) — /finance/daily-income 이 입금 완료 수금과 은행 입금을 날짜별로 더해 줘요.
@MainActor
final class DailyIncomeTests: XCTestCase {
    private func makeClient(isFA: Bool = true) -> (APIClient, InMemoryTokenStorage) {
        let tokenStorage = InMemoryTokenStorage()
        if isFA { try? tokenStorage.save(AuthToken(accessToken: MockTransport.faToken, refreshToken: "r"), persistent: false) }
        return (APIClient(baseURL: MockTransport.baseURL, transport: MockTransport(latencyNanoseconds: 0), tokenStorage: tokenStorage), tokenStorage)
    }

    private func day(_ month: Int, _ day: Int) -> Date {
        let year = Calendar.current.component(.year, from: Date())
        return Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func testIncludesReceiptsAndBankDepositsPerDay() async throws {
        let repository = FinanceRepositoryImpl(client: makeClient().0)
        // Mock 수금: 10/12 2,800,000 · 10/18 3,600,000 (입금 완료), 10/29 2,500,000 (입금 대기) · 은행 입금 10/15 1,000,000
        let rows = try await repository.fetchDailyIncome(days: 7, endingAt: day(10, 18))
        XCTAssertEqual(rows.count, 7)
        XCTAssertEqual(rows.first?.day, day(10, 12))
        XCTAssertEqual(rows.last?.day, day(10, 18))
        XCTAssertEqual(rows.map(\.income), [2_800_000, 0, 0, 1_000_000, 0, 0, 3_600_000], "빈 날은 0원")
    }

    func testPendingAndOutOfRangeAreIgnored() async throws {
        let repository = FinanceRepositoryImpl(client: makeClient().0)
        let rows = try await repository.fetchDailyIncome(days: 14, endingAt: day(10, 31))
        XCTAssertEqual(rows.reduce(0) { $0 + $1.income }, 3_600_000, "10/29 입금 대기 · 10/12 기간 밖은 빼요")
    }

    func testHomeRangeSwitchesChartAndAverage() async throws {
        let (client, storage) = makeClient()
        let viewModel = DIContainer(apiClient: client, tokenStorage: storage).makeHomeViewModel()
        await viewModel.load()
        let finance = try XCTUnwrap(viewModel.state.value?.finance)
        XCTAssertEqual(viewModel.chartValues(finance), finance.trend)
        XCTAssertEqual(viewModel.chartAverageText(finance)?.hasPrefix("최근 \(finance.trend.count)개월 평균"), true)

        await viewModel.selectRange(.week)
        XCTAssertEqual(viewModel.chartRange, .week)
        XCTAssertEqual(viewModel.chartValues(finance).count, 7)
        XCTAssertNil(viewModel.chartPlaceholder)
        XCTAssertEqual(viewModel.chartAverageText(finance)?.hasPrefix("최근 7일 하루 평균"), true)

        await viewModel.selectRange(.monthly)
        XCTAssertEqual(viewModel.chartValues(finance), finance.trend)
    }

    func testMemberDailyFailsWithMessage() async {
        let (client, storage) = makeClient(isFA: false)
        let viewModel = DIContainer(apiClient: client, tokenStorage: storage).makeHomeViewModel()
        await viewModel.selectRange(.month)
        guard case .failed = viewModel.daily else { return XCTFail("수금 내역 권한이 없으면 실패해요") }
        XCTAssertNotNil(viewModel.chartPlaceholder)
    }
}
