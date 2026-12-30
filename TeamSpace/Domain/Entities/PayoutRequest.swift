import Foundation

/// 지급 요청 상태 — 서버 문자열 그대로 (재정권한 분리제)
enum PayoutStatus: String, CaseIterable, Hashable, Sendable {
    case waiting = "지급 대기"
    case read = "확인함"
    case paid = "지급 완료"
    case held = "보류"
    case canceled = "취소"

    /// Founder 가 아직 지급 · 보류할 수 있는 상태
    var isOpen: Bool { self == .waiting || self == .read }
}

/// Founder 지급 요청 — FA 가 승인한 비용을 Founder 에게 지급해 달라고 보내고, Founder 가 지급 후 완료로 처리해요.
/// `/payout-requests` (TeamSpace-backend `workflows.py`, 웹 `lib/payouts.ts`)
struct PayoutRequest: Equatable, Identifiable, Sendable {
    let id: String
    /// 예) PAY-2026-012
    let code: String
    let approvalId: String
    let approvalTitle: String
    let title: String
    let amount: Int
    let purpose: String
    let payee: String
    let bankName: String
    let accountHolder: String
    /// FA · Admin · Founder 응답에만 와요.
    let accountNumber: String
    /// 지급 희망일 "YYYY-MM-DD"
    let dueDate: String
    let memo: String
    let files: [FileAttachment]
    let status: PayoutStatus
    let requestedBy: String
    let requestedAt: Date?
    let readBy: String
    let readAt: Date?
    let paidBy: String
    /// 지급일 "YYYY-MM-DD"
    let paidAt: String
    let paidAmount: Int?
    let paidNote: String
    let paidFiles: [FileAttachment]
    let holdReason: String
    let heldAt: Date?
    let canceledAt: Date?

    /// 지급 완료면 실제 지급액, 아니면 요청 금액
    var shownAmount: Int {
        status == .paid ? (paidAmount ?? amount) : amount
    }
}

/// POST /payout-requests — 승인된 비용 결재 내용을 미리 채워요.
struct PayoutDraft: Equatable, Sendable {
    var approvalId: String
    var title: String
    var amount: Int
    var purpose: String
    var payee: String
    var bankName: String = ""
    var accountHolder: String
    var accountNumber: String = ""
    var dueDate: Date
    var memo: String = ""
    /// 결재에 붙은 견적서 · 영수증 업로드 id 를 그대로 넘겨요.
    var fileIds: [String] = []

    /// 웹 `PayoutRequestModal` 의 `ready` 와 같아요.
    var isReady: Bool {
        let filled = [title, purpose, payee, bankName, accountHolder, accountNumber].allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return filled && amount > 0
    }
}

/// POST /payout-requests/{id}/paid
struct PayoutPaidInput: Equatable, Sendable {
    var paidAt: Date
    var paidAmount: Int
    var note: String = ""
    /// 이체 확인증 업로드 id
    var fileIds: [String] = []
}
