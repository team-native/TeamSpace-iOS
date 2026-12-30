import Foundation

/// 지급 요청 Mock — 서버 `workflows.py` 의 상태 규칙(지급 대기 → 확인함 → 지급 완료 · 보류 · 취소)을 그대로 따라요.
final class MockPayoutStore: @unchecked Sendable {
    private let lock = NSLock()
    private var nextId = 3
    private var items: [[String: Any]]

    init(now: Date = Date()) {
        func at(_ days: Double) -> String { Self.iso(now.addingTimeInterval(-days * 86_400)) }
        func day(_ days: Double) -> String { PayoutDay.string(now.addingTimeInterval(-days * 86_400)) }
        let base: [String: Any] = [
            "approvalTitle": "", "payee": "옥물결", "bankName": "카카오뱅크", "accountHolder": "옥물결", "accountNumber": "3333011234567",
            "memo": "", "files": [], "readBy": NSNull(), "readAt": NSNull(), "paidBy": NSNull(), "paidAt": NSNull(), "paidAmount": NSNull(),
            "paidNote": NSNull(), "paidFiles": [], "holdReason": NSNull(), "heldAt": NSNull(), "canceledAt": NSNull(), "cancelReason": NSNull(),
            "requestedBy": "양지우", "requestedById": "7"
        ]
        items = [
            base.merging([
                "id": "2", "code": "PAY-2026-002", "approvalId": "5", "approvalTitle": "디자인 에셋 구독", "title": "디자인 에셋 구독",
                "amount": 120_000, "purpose": "디자인 팀 공용 에셋 구독 1년치", "dueDate": day(-3), "status": "지급 대기", "requestedAt": at(1)
            ]) { $1 },
            base.merging([
                "id": "1", "code": "PAY-2026-001", "approvalId": "4", "approvalTitle": "Figma 팀 플랜 갱신", "title": "Figma 팀 플랜 갱신",
                "amount": 540_000, "purpose": "Figma 팀 플랜 연간 갱신", "dueDate": day(20), "status": "지급 완료", "requestedAt": at(26),
                "readBy": "김대표", "readAt": at(25), "paidBy": "김대표", "paidAt": day(24), "paidAmount": 540_000, "paidNote": "카드 결제 후 이체"
            ]) { $1 }
        ]
    }

    func listJSON(approvalId: String?) -> String {
        lock.lock()
        defer { lock.unlock() }
        let shown = items.filter { approvalId == nil || ($0["approvalId"] as? String) == approvalId }
        return Self.json(["items": shown, "nextCursor": NSNull()])
    }

    func detail(id: String) -> (status: Int, json: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let item = items.first(where: { ($0["id"] as? String) == id }) else { return (404, #"{"detail":"지급 요청을 찾을 수 없습니다."}"#) }
        return (200, Self.json(item))
    }

    /// POST /payout-requests — 같은 결재에 취소 아닌 요청이 있으면 409
    func create(_ body: [String: Any], requester: String, files: [[String: Any]] = [], now: Date = Date()) -> (status: Int, json: String) {
        lock.lock()
        defer { lock.unlock() }
        let approvalId = String(describing: body["approvalId"] ?? "")
        if items.contains(where: { ($0["approvalId"] as? String) == approvalId && ($0["status"] as? String) != "취소" }) {
            return (409, #"{"detail":"해당 결재의 취소되지 않은 지급 요청이 이미 있습니다."}"#)
        }
        let id = String(nextId)
        nextId += 1
        var item = body
        item["id"] = id
        item["code"] = String(format: "PAY-2026-%03d", Int(id) ?? 0)
        item["approvalId"] = approvalId
        item["approvalTitle"] = body["title"] ?? ""
        item["status"] = "지급 대기"
        item["requestedBy"] = requester
        item["requestedAt"] = Self.iso(now)
        item["files"] = files
        item["paidFiles"] = []
        items.insert(item, at: 0)
        return (201, Self.json(item))
    }

    /// read · paid · hold · resume · cancel
    func act(id: String, action: String, body: [String: Any], actor: String, files: [[String: Any]] = [], now: Date = Date()) -> (status: Int, json: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let index = items.firstIndex(where: { ($0["id"] as? String) == id }) else { return (404, #"{"detail":"지급 요청을 찾을 수 없습니다."}"#) }
        var item = items[index]
        let status = item["status"] as? String ?? ""
        let open = ["지급 대기", "확인함"].contains(status)
        switch action {
        case "read":
            if status == "지급 대기" { item.merge(["status": "확인함", "readBy": actor, "readAt": Self.iso(now)]) { $1 } }
        case "paid":
            guard open else { return (409, #"{"detail":"지급 대기 또는 확인함 상태에서만 지급 완료할 수 있습니다."}"#) }
            item.merge(["status": "지급 완료", "paidBy": actor, "paidAt": body["paidAt"] ?? "", "paidAmount": body["paidAmount"] ?? 0, "paidNote": body["note"] ?? "", "paidFiles": files]) { $1 }
        case "hold":
            guard open else { return (409, #"{"detail":"지급 대기 또는 확인함 상태에서만 보류할 수 있습니다."}"#) }
            item.merge(["status": "보류", "holdReason": body["reason"] ?? "", "heldAt": Self.iso(now)]) { $1 }
        case "resume":
            guard status == "보류" else { return (409, #"{"detail":"보류 상태인 지급 요청만 다시 진행할 수 있습니다."}"#) }
            item["status"] = "확인함"
        case "cancel":
            guard !["지급 완료", "취소"].contains(status) else { return (409, #"{"detail":"지급 완료 또는 취소된 요청은 다시 취소할 수 없습니다."}"#) }
            item.merge(["status": "취소", "canceledAt": Self.iso(now), "cancelReason": body["reason"] ?? ""]) { $1 }
        default:
            return (404, #"{"detail":"Not Found"}"#)
        }
        items[index] = item
        return (200, Self.json(item))
    }

    private static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        return formatter.string(from: date)
    }

    private static func json(_ value: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]) else { return "null" }
        return String(decoding: data, as: UTF8.self)
    }
}
