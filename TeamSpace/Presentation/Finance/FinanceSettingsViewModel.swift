import Foundation
import Observation

/// 재무 요약 설정 [FA · Admin] — 운영 · 적립 풀의 지출 전 금액과 들어온 돈을 나눌 비율
/// 비율은 운영만 고르고 적립은 나머지(100 - 운영)예요. 배당풀이 남아 있으면 운영풀로 옮겨 저장해요.
@Observable
@MainActor
final class FinanceSettingsViewModel {
    /// 입력 중인 풀 한 줄
    struct Row: Equatable, Identifiable {
        let pool: FinanceSettingsPool
        var amountText: String
        var ratioText: String

        var id: String { pool.id }

        init(_ pool: FinanceSettingsPool) {
            self.pool = pool
            amountText = String(pool.amount)
            ratioText = String(pool.ratio)
        }

        var amount: Int? { Int(amountText.filter(\.isNumber)) }
        var ratio: Int? { Int(ratioText.filter(\.isNumber)) }

        var edited: FinanceSettingsPool? {
            guard let amount, let ratio else { return nil }
            var pool = pool
            pool.amount = amount
            pool.ratio = ratio
            return pool
        }
    }

    private(set) var state: ViewState<[FinanceSettingsPool]> = .idle
    var rows: [Row] = []
    private(set) var isSaving = false
    /// 불러올 때 배당풀이 있어 운영풀로 옮긴 금액 — 저장하면 서버에도 반영돼요.
    private(set) var movedDividendAmount: Int?
    var toastMessage: String?
    var errorMessage: String?

    private let user: AuthUser
    private let fetchFinanceSettingsUseCase: FetchFinanceSettingsUseCase
    private let saveFinanceSettingsUseCase: SaveFinanceSettingsUseCase

    init(user: AuthUser, fetchFinanceSettingsUseCase: FetchFinanceSettingsUseCase, saveFinanceSettingsUseCase: SaveFinanceSettingsUseCase) {
        self.user = user
        self.fetchFinanceSettingsUseCase = fetchFinanceSettingsUseCase
        self.saveFinanceSettingsUseCase = saveFinanceSettingsUseCase
    }

    var ratioTotal: Int { rows.reduce(0) { $0 + ($1.ratio ?? 0) } }

    /// "합계 100%" · "합계 90% — 100%가 되게 해 주세요"
    var ratioText: String {
        ratioTotal == 100 ? "합계 100%" : "합계 \(ratioTotal)% — 100%가 되게 해 주세요"
    }

    /// "모든 풀 9,000,000원"
    var amountTotalText: String {
        "모든 풀 \(TSFormat.won(rows.reduce(0) { $0 + ($1.amount ?? 0) }))"
    }

    /// 운영풀 비율 (%) — 바꾸면 적립풀은 100 - 운영으로 맞춰요.
    var operationRatio: Int {
        get { rows.first { $0.id == "operation" }?.ratio ?? 0 }
        set {
            let value = Swift.min(Swift.max(newValue, 0), 100)
            for index in rows.indices {
                if rows[index].id == "operation" { rows[index].ratioText = String(value) }
                if rows[index].id == "reserve" { rows[index].ratioText = String(100 - value) }
            }
        }
    }

    /// "운영 70% · 적립 30%"
    var ratioSummaryText: String {
        rows.map { "\($0.pool.label.replacingOccurrences(of: "풀", with: "")) \($0.ratio ?? 0)%" }.joined(separator: " · ")
    }

    var hasChanges: Bool {
        movedDividendAmount != nil || rows.compactMap(\.edited) != loaded || rows.contains { $0.edited == nil }
    }

    /// 불러온 값 (배당풀을 운영풀로 옮긴 뒤)
    private var loaded: [FinanceSettingsPool] = []

    var canSave: Bool {
        !isSaving && hasChanges && ratioTotal == 100 && rows.allSatisfy { $0.edited != nil }
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let fetched = try await fetchFinanceSettingsUseCase.execute(user: user)
            let merged = fetched.mergingDividendIntoOperation()
            state = .loaded(fetched)
            loaded = merged.pools
            movedDividendAmount = merged.movedAmount
            rows = merged.pools.map(Row.init)
        } catch AppError.forbidden {
            state = .forbidden
        } catch {
            AppLog.record(error, context: "finance.settings.load")
            if state.value == nil { state = .failed(error) }
        }
    }

    func save() async {
        guard canSave else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let saved = try await saveFinanceSettingsUseCase.execute(rows.compactMap(\.edited), user: user)
            state = .loaded(saved)
            loaded = saved
            movedDividendAmount = nil
            rows = saved.map(Row.init)
            toastMessage = "재무 설정을 저장했어요"
        } catch {
            AppLog.record(error, context: "finance.settings.save")
            errorMessage = error.userMessage
        }
    }

    /// 불러온 값으로 되돌려요.
    func reset() {
        rows = loaded.map(Row.init)
    }
}
