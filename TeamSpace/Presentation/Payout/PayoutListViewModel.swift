import Foundation
import Observation

/// 지급 요청함 — FA 가 보낸 지급 요청과 Founder 의 처리 상태 (웹 /inhouse/payouts)
@Observable
@MainActor
final class PayoutListViewModel {
    private(set) var state: ViewState<[PayoutRequest]> = .idle
    /// nil = 전체
    var filter: PayoutStatus?

    let user: AuthUser
    private let fetchPayoutsUseCase: FetchPayoutsUseCase
    private let now: () -> Date

    init(user: AuthUser, fetchPayoutsUseCase: FetchPayoutsUseCase, now: @escaping () -> Date = Date.init) {
        self.user = user
        self.fetchPayoutsUseCase = fetchPayoutsUseCase
        self.now = now
    }

    var isFounder: Bool { user.can(.handlePayout) }

    var headline: String {
        isFounder ? "FA가 승인한 비용이에요. 지급한 뒤 '지급 완료'로 처리해 주세요." : "승인한 비용을 Founder에게 지급 요청하고, 지급까지 여기서 확인해요."
    }

    private var all: [PayoutRequest] { state.value ?? [] }

    var shown: [PayoutRequest] {
        all.filter { filter == nil || $0.status == filter }
    }

    func count(_ status: PayoutStatus?) -> Int {
        status.map { status in all.filter { $0.status == status }.count } ?? all.count
    }

    var openCount: Int { all.filter(\.status.isOpen).count }
    var openAmount: Int { all.filter(\.status.isOpen).reduce(0) { $0 + $1.amount } }

    var paidThisMonthCount: Int {
        let month = String(PayoutDay.string(now()).prefix(7))
        return all.filter { $0.status == .paid && $0.paidAt.hasPrefix(month) }.count
    }

    func load() async {
        guard user.can(.viewPayouts) else {
            state = .forbidden
            return
        }
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await fetchPayoutsUseCase.execute())
        } catch AppError.forbidden {
            state = .forbidden
        } catch {
            AppLog.record(error, context: "payout.list")
            if state.value == nil { state = .failed(error) }
        }
    }
}
