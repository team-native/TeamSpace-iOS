import Foundation

/// 재무 요약 설정의 풀 하나 — GET /admin/finance/settings `pools[]`
/// `{ id: "operation", label: "운영풀", amount, ratio, color, note }`
struct FinanceSettingsPool: Equatable, Identifiable, Sendable {
    let id: String
    var label: String
    /// 지금 쌓인 금액 (원)
    var amount: Int
    /// 새 수금이 들어올 때 나눌 비율 (%)
    var ratio: Int
    /// 웹에서 쓰는 색 · 설명 — 앱은 고치지 않고 그대로 돌려보내요.
    let color: String?
    let note: String?

    /// 아직 설정이 없을 때 — 배당풀은 없애고 운영 · 적립 두 풀 (서버 기본 60 · 30 · 10 의 배당 10 을 운영에 더해요)
    static let defaults: [FinanceSettingsPool] = [
        FinanceSettingsPool(id: "operation", label: "운영풀", amount: 0, ratio: 70, color: "#3182f6", note: "운영 자금"),
        FinanceSettingsPool(id: "reserve", label: "적립풀", amount: 0, ratio: 30, color: "#7c5cff", note: "예비 자금")
    ]
}

extension Array where Element == FinanceSettingsPool {
    /// 배당풀을 없애요 — 쌓인 금액과 비율은 운영풀로 옮겨요. 옮긴 금액도 같이 돌려줘요.
    func mergingDividendIntoOperation() -> (pools: [FinanceSettingsPool], movedAmount: Int?) {
        let dividends = filter { $0.id == "dividend" }
        guard !dividends.isEmpty else { return (self, nil) }
        let amount = dividends.reduce(0) { $0 + $1.amount }
        let ratio = dividends.reduce(0) { $0 + $1.ratio }
        var pools = filter { $0.id != "dividend" }
        if let index = pools.firstIndex(where: { $0.id == "operation" }) {
            pools[index].amount += amount
            pools[index].ratio += ratio
        } else {
            var operation = FinanceSettingsPool.defaults[0]
            operation.amount = amount
            operation.ratio = ratio
            pools.insert(operation, at: 0)
        }
        return (pools, amount)
    }
}
