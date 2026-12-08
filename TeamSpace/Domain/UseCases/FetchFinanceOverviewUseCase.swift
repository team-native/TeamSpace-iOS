import Foundation

struct FetchFinanceOverviewUseCase {
    private let financeRepository: FinanceRepository

    init(financeRepository: FinanceRepository) {
        self.financeRepository = financeRepository
    }

    /// 풀은 운영 → 적립 순으로 보여줍니다. (배당풀은 운영풀에 합쳐요)
    func execute(month: Date) async throws -> FinanceOverview {
        let overview = try await financeRepository.fetchOverview(month: month)
        let order: [FinancePoolKind] = [.operation, .reserve, .unknown]
        let pools = overview.pools.mergingDividendIntoOperation().sorted {
            (order.firstIndex(of: $0.kind) ?? order.count) < (order.firstIndex(of: $1.kind) ?? order.count)
        }
        return FinanceOverview(
            month: overview.month,
            collectedAmount: overview.collectedAmount,
            isDemo: overview.isDemo,
            pools: pools,
            availableAmount: overview.availableAmount,
            changeRate: overview.changeRate,
            income: overview.income,
            expense: overview.expense,
            updatedAt: overview.updatedAt,
            surplus: overview.surplus
        )
    }
}
