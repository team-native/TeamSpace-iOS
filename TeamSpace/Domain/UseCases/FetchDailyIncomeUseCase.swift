import Foundation

/// 02-1 홈 일별 수금 — 최근 7 · 14 · 30일 (재정 권한이 없으면 403)
struct FetchDailyIncomeUseCase: Sendable {
    private let financeRepository: FinanceRepository

    init(financeRepository: FinanceRepository) {
        self.financeRepository = financeRepository
    }

    func execute(days: Int, endingAt day: Date = Date()) async throws -> [DailyIncome] {
        try await financeRepository.fetchDailyIncome(days: days, endingAt: day)
    }
}
