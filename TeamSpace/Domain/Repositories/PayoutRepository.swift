import Foundation

/// Founder 지급 요청 — 목록 · 상세 [FA · Admin · Founder], 보내기 · 취소 [FA · Admin], 확인 · 지급 · 보류 [Founder]
protocol PayoutRepository: Sendable {
    func fetchPayouts(approvalId: String?) async throws -> [PayoutRequest]
    func fetchPayout(id: String) async throws -> PayoutRequest
    func create(_ draft: PayoutDraft) async throws -> PayoutRequest
    func markRead(id: String) async throws -> PayoutRequest
    func markPaid(id: String, input: PayoutPaidInput) async throws -> PayoutRequest
    func hold(id: String, reason: String) async throws -> PayoutRequest
    func resume(id: String) async throws -> PayoutRequest
    func cancel(id: String, reason: String) async throws -> PayoutRequest
}
