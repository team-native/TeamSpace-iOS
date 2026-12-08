import Foundation

/// 불러온 은행 거래 — FA · Admin 만. 최근 거래가 먼저
struct FetchBankImportsUseCase {
    private let bankImportRepository: BankImportRepository

    init(bankImportRepository: BankImportRepository) {
        self.bankImportRepository = bankImportRepository
    }

    func execute(user: AuthUser) async throws -> [BankImport] {
        guard user.can(.manageBankImports) else { throw AppError.forbidden("은행 거래는 FA · 관리자만 관리할 수 있어요.") }
        return try await bankImportRepository.fetchImports().sorted { $0.date > $1.date }
    }
}

/// 은행 거래 확인 · 확인 취소 — 반영된 거래는 바꿀 수 없어요. (웹과 같이 제외 · 계약 연결은 없어요)
struct ReviewBankImportUseCase {
    enum Action: Equatable, Sendable {
        case confirm
        case unconfirm
    }

    private let bankImportRepository: BankImportRepository

    init(bankImportRepository: BankImportRepository) {
        self.bankImportRepository = bankImportRepository
    }

    func execute(_ item: BankImport, action: Action, user: AuthUser) async throws -> BankImport {
        guard user.can(.manageBankImports) else { throw AppError.forbidden("은행 거래는 FA · 관리자만 관리할 수 있어요.") }
        guard item.status != .committed else { throw AppError.invalidInput("이미 재정에 반영된 거래예요.") }
        switch action {
        case .confirm:
            guard item.canConfirm else { return item }
        case .unconfirm:
            guard item.status == .confirmed else { return item }
        }
        let result = try await bankImportRepository.review(
            id: item.id, confirm: action == .confirm, exclude: false, matchedProject: nil
        )
        var updated = item
        updated.status = result.status
        updated.matchedProject = result.matchedProject ?? item.matchedProject
        return updated
    }
}

/// 확인 완료 거래를 재정에 반영 — 입금은 수금, 출금은 지출로 들어가요.
struct CommitBankImportsUseCase {
    private let bankImportRepository: BankImportRepository

    init(bankImportRepository: BankImportRepository) {
        self.bankImportRepository = bankImportRepository
    }

    func execute(_ items: [BankImport], user: AuthUser) async throws -> BankImportCommitResult {
        guard user.can(.manageBankImports) else { throw AppError.forbidden("은행 거래는 FA · 관리자만 관리할 수 있어요.") }
        let rowIds = items.filter { $0.status == .confirmed }.map(\.id)
        guard !rowIds.isEmpty else { throw AppError.invalidInput("반영할 확인 완료 거래가 없어요.") }
        return try await bankImportRepository.commit(rowIds: rowIds)
    }
}

/// 계좌 연동 상태 [FA · Admin]
struct FetchBankAccountUseCase {
    private let bankImportRepository: BankImportRepository

    init(bankImportRepository: BankImportRepository) {
        self.bankImportRepository = bankImportRepository
    }

    func execute(user: AuthUser) async throws -> BankAccountStatus {
        guard user.can(.manageBankImports) else { throw AppError.forbidden("은행 거래는 FA · 관리자만 관리할 수 있어요.") }
        return try await bankImportRepository.fetchAccount()
    }
}

/// 은행에서 새 거래 불러오기 — 서버는 Admin · FA 만 허용해요.
struct SyncBankTransactionsUseCase {
    private let bankImportRepository: BankImportRepository

    init(bankImportRepository: BankImportRepository) {
        self.bankImportRepository = bankImportRepository
    }

    func execute(user: AuthUser) async throws -> BankSyncResult {
        guard user.can(.manageBankImports) else { throw AppError.forbidden("은행 거래는 FA · 관리자만 관리할 수 있어요.") }
        return try await bankImportRepository.sync()
    }
}
