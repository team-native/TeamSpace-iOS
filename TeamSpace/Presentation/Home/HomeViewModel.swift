import Foundation
import Observation

/// 02-1 홈
@Observable
@MainActor
final class HomeViewModel {
    private(set) var state: ViewState<DashboardHome> = .idle
    var financeMode: HomeFinanceMode = .available
    private(set) var chartRange: HomeChartRange = .monthly
    /// 최근 N일 수금 — 월별이면 쓰지 않아요.
    private(set) var daily: ViewState<[DailyIncome]> = .idle

    private let fetchDashboardHomeUseCase: FetchDashboardHomeUseCase
    private let fetchDailyIncomeUseCase: FetchDailyIncomeUseCase?

    init(fetchDashboardHomeUseCase: FetchDashboardHomeUseCase, fetchDailyIncomeUseCase: FetchDailyIncomeUseCase? = nil) {
        self.fetchDashboardHomeUseCase = fetchDashboardHomeUseCase
        self.fetchDailyIncomeUseCase = fetchDailyIncomeUseCase
    }

    /// 기간을 바꾸면 그 기간의 일별 수금을 새로 받아요. 늦게 온 이전 응답은 버려요.
    func selectRange(_ range: HomeChartRange) async {
        chartRange = range
        guard range != .monthly, let fetchDailyIncomeUseCase else {
            daily = .idle
            return
        }
        daily = .loading
        do {
            let rows = try await fetchDailyIncomeUseCase.execute(days: range.rawValue)
            guard chartRange == range else { return }
            daily = .loaded(rows)
        } catch {
            guard chartRange == range else { return }
            AppLog.record(error, context: "home.dailyIncome")
            daily = .failed(error)
        }
    }

    /// 그래프에 그릴 수금 — 월별은 서버 흐름, 일별은 받아 온 값
    func chartValues(_ finance: FinanceSummary) -> [Int] {
        chartRange == .monthly ? finance.trend : (daily.value?.map(\.income) ?? [])
    }

    /// "최근 7개월 평균 1,200,000원" · "최근 7일 하루 평균 …"
    func chartAverageText(_ finance: FinanceSummary) -> String? {
        let values = chartValues(finance)
        guard !values.isEmpty else { return nil }
        let average = Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
        let period = chartRange == .monthly ? "최근 \(values.count)개월 평균" : "최근 \(chartRange.rawValue)일 하루 평균"
        return "\(period) \(TSFormat.won(average))"
    }

    /// 일별을 고른 뒤 아직 못 그릴 때 보여줄 문구
    var chartPlaceholder: String? {
        guard chartRange != .monthly else { return nil }
        switch daily {
        case .failed(let error): return error.userMessage
        case .loaded: return nil
        default: return "일별 수금을 불러오는 중이에요…"
        }
    }

    var unreadNotificationCount: Int {
        state.value?.unreadNotificationCount ?? 0
    }

    /// "옥물결 님, 오늘 확인할 일이 3건 있어요."
    func greeting(for name: String) -> String {
        guard let count = state.value?.todayTaskCount, count > 0 else {
            return "\(name) 님, 오늘 확인할 일은 모두 끝냈어요."
        }
        return "\(name) 님, 오늘 확인할 일이 \(count)건 있어요."
    }

    /// 선택한 기준의 금액
    func financeAmount(_ finance: FinanceSummary) -> Int {
        switch financeMode {
        case .available: return finance.availableAmount
        case .holding: return finance.holdingAmount
        }
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await fetchDashboardHomeUseCase.execute())
        } catch AppError.forbidden {
            state = .forbidden
        } catch {
            AppLog.record(error, context: "dashboardHome.load")
            // 당겨서 새로고침이 실패하면 보던 내용은 그대로 둡니다.
            if state.value == nil { state = .failed(error) }
        }
    }
}
