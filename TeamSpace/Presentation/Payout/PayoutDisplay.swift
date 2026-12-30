import Foundation

extension PayoutStatus: BadgeRepresentable {
    var badgeTitle: String { rawValue }

    /// 웹 `PAYOUT_TONE` 과 같은 색
    var badgeTone: BadgeTone {
        switch self {
        case .waiting: return .warning
        case .read: return .primary
        case .paid: return .positive
        case .held: return .negative
        case .canceled: return .neutral
        }
    }
}

extension PayoutRequest {
    /// 목록 한 줄 보조 문구 — "PAY-2026-002 · 옥물결 · 요청 12.29"
    var listMeta: String {
        [code, payee, requestedAt.map { "요청 \(TSFormat.monthDay($0))" }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// 목록 오른쪽 날짜 — 지급 완료면 지급일, 아니면 희망일
    var listDateText: String {
        if status == .paid, !paidAt.isEmpty { return "지급 \(paidAt)" }
        return dueDate.isEmpty ? "" : "희망일 \(dueDate)"
    }

    /// FA 쪽 상태 설명 (웹 결재 상세 카드 · 지급 요청 상세와 같은 문구)
    var requesterStatusText: String {
        switch status {
        case .waiting: return "Founder에게 보냈어요. 아직 확인 전이에요."
        case .read: return "Founder가 \(readAt.map(TSFormat.dateTime) ?? "")에 확인했어요. 지급을 기다리고 있어요."
        case .paid: return "\(paidBy.isEmpty ? "Founder" : paidBy)님이 \(paidAt) 지급했어요."
        case .held: return "Founder가 지급을 보류했어요. \(holdReason)"
        case .canceled: return "취소한 요청이에요."
        }
    }
}
