import Foundation

/// 지급 요청 목록 · 상세 · 결재에 걸린 요청
struct FetchPayoutsUseCase {
    private let payoutRepository: PayoutRepository

    init(payoutRepository: PayoutRepository) {
        self.payoutRepository = payoutRepository
    }

    func execute() async throws -> [PayoutRequest] {
        try await payoutRepository.fetchPayouts(approvalId: nil)
    }

    func detail(id: String) async throws -> PayoutRequest {
        try await payoutRepository.fetchPayout(id: id)
    }

    /// 결재 하나에 걸린 요청 중 취소되지 않은 것 (있으면 다시 보내지 않아요)
    func forApproval(_ approvalId: Int) async throws -> PayoutRequest? {
        try await payoutRepository.fetchPayouts(approvalId: String(approvalId)).first { $0.status != .canceled }
    }
}

/// 지급 요청 보내기 · 처리 — 서버가 상태 규칙과 권한을 최종 판단해요.
struct ManagePayoutUseCase {
    enum Action: Equatable, Sendable {
        case read
        case paid(PayoutPaidInput)
        case hold(reason: String)
        case resume
        case cancel(reason: String)
    }

    private let payoutRepository: PayoutRepository

    init(payoutRepository: PayoutRepository) {
        self.payoutRepository = payoutRepository
    }

    func create(_ draft: PayoutDraft) async throws -> PayoutRequest {
        guard draft.isReady else { throw AppError.invalidInput("필수 항목을 모두 채워 주세요.") }
        var trimmed = draft
        for keyPath in [\PayoutDraft.title, \.purpose, \.payee, \.bankName, \.accountHolder, \.accountNumber, \.memo] {
            trimmed[keyPath: keyPath] = trimmed[keyPath: keyPath].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return try await payoutRepository.create(trimmed)
    }

    func execute(_ action: Action, id: String) async throws -> PayoutRequest {
        switch action {
        case .read:
            return try await payoutRepository.markRead(id: id)
        case .paid(let input):
            guard input.paidAmount > 0 else { throw AppError.invalidInput("지급한 금액을 입력해 주세요.") }
            return try await payoutRepository.markPaid(id: id, input: input)
        case .hold(let reason):
            let reason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !reason.isEmpty else { throw AppError.invalidInput("보류 사유를 적어 주세요.") }
            return try await payoutRepository.hold(id: id, reason: reason)
        case .resume:
            return try await payoutRepository.resume(id: id)
        case .cancel(let reason):
            return try await payoutRepository.cancel(id: id, reason: reason.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
}
