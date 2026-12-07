import Foundation

/// 결재 Mock 서버 저장소 — Figma 05-1 · 05-2 예시 내용
/// 작성 · 목록 · 상세 · 승인 · 반려 · 의견 · 취소는 서버 develop `/approvals` 형식으로 내려줘요. (보는 사람 = 내 id 1)
/// 승인 · 반려 · 제출을 하면 상태가 메모리에 기억돼요.
final class MockApprovalStore: @unchecked Sendable {
    struct Item: Encodable {
        let id: Int
        let kind: String
        var title: String
        var amount: Int?
        var status: String
        let requesterName: String
        let requesterDepartment: String
        var summary: String?
        var updatedAt: String
        /// true: 내가 올린 결재 / false: 받은 결재
        let isMine: Bool
    }

    struct Comment: Encodable {
        let id: Int
        let authorName: String
        let body: String
        let createdAt: String
    }

    private let lock = NSLock()
    private var storage: [Item]
    private var comments: [Int: [Comment]] = [:]
    private var nextCommentId = 1_000
    private var nextDocumentId = 100
    /// 승인 · 반려 · 취소로 바뀐 결재선 (없으면 상태로 만들어요)
    private var lines: [Int: [Step]] = [:]
    private var rejectReasons: [Int: String] = [3: "사용 기간과 인원별 산출 근거를 보완해 주세요.", 14: "같은 도구를 이미 구독하고 있어요."]
    static let viewerId = 1
    /// 새로 작성한 문서의 상세 항목 · 사유
    private var drafts: [Int: (fields: [(String, String)], reason: String)] = [:]

    init(now: Date = Date()) {
        let formatter = ISO8601DateFormatter()
        func ago(days: Double) -> String { formatter.string(from: now.addingTimeInterval(-days * 86_400)) }
        func mine(_ id: Int, _ title: String, _ amount: Int?, _ status: String, _ days: Double) -> Item {
            Item(id: id, kind: "EXPENSE", title: title, amount: amount, status: status, requesterName: "옥물결",
                 requesterDepartment: "Design", summary: nil, updatedAt: ago(days: days), isMine: true)
        }
        storage = [
            mine(1, "Book-on 테스트 기기 구매", 420_000, "IN_REVIEW", 0.02),
            mine(2, "11월 워크숍 장소 대관", nil, "DRAFT", 0.5),
            mine(3, "외부 강사 섭외비", 300_000, "REJECTED", 23),
            mine(4, "Figma 팀 플랜 갱신", 540_000, "APPROVED", 27),
            mine(5, "디자인 에셋 구독", 120_000, "APPROVED", 35),
            mine(6, "행사 현수막 제작", 85_000, "APPROVED", 40),
            mine(7, "MoSS 서버 비용", 66_000, "PENDING", 1.5),
            Item(id: 11, kind: "STAFFING", title: "Book-on 프로젝트 인력 지원", amount: nil, status: "PENDING",
                 requesterName: "이시우", requesterDepartment: "PMO", summary: "iOS 1명 · 8월~10월",
                 updatedAt: ago(days: 0.001), isMine: false),
            Item(id: 12, kind: "EXPENSE", title: "디자인 리뷰 외부 장소 대관", amount: 150_000, status: "PENDING",
                 requesterName: "오잉", requesterDepartment: "Design", summary: nil, updatedAt: ago(days: 1), isMine: false),
            Item(id: 13, kind: "EXPENSE", title: "BRIDGE 테스트 단말 대여", amount: 80_000, status: "APPROVED",
                 requesterName: "김민규", requesterDepartment: "Dev", summary: nil, updatedAt: ago(days: 4), isMine: false),
            Item(id: 14, kind: "EXPENSE", title: "중복 구독 결제 요청", amount: 29_000, status: "REJECTED",
                 requesterName: "이채율", requesterDepartment: "Dev", summary: nil, updatedAt: ago(days: 9), isMine: false)
        ]
        comments[1] = [Comment(id: 1, authorName: "이시우", body: "모델명만 견적서에 추가해 주세요!", createdAt: ago(days: 0.01))]
    }

    func items(mine: Bool) -> [Item] {
        lock.lock()
        defer { lock.unlock() }
        return storage.filter { $0.isMine == mine }
    }

    func item(id: Int) -> Item? {
        lock.lock()
        defer { lock.unlock() }
        return storage.first { $0.id == id }
    }

    // MARK: 서버 develop /approvals 형식

    struct Step {
        let who: String
        let userId: Int
        let role: String
        var state: String
        var at: String
    }

    private static let kindNames = [
        "EXPENSE": "비용 승인", "STAFFING": "인력 지원", "PROJECT_REQUEST": "프로젝트 요청",
        "PROJECT_APPROVAL": "프로젝트 승인",
        "OPERATION_REQUEST": "운영 요청", "ETC": "기타 내부 문서"
    ]
    private static let statusNames = [
        "DRAFT": "작성 중", "PENDING": "결재 대기", "IN_REVIEW": "검토 중",
        "APPROVED": "승인", "REJECTED": "반려", "CANCELLED": "취소"
    ]

    /// 결재선 — 내가 올린 결재: 나(기안) → 안율(검토) → 김민준(승인) → 이시우(승인)
    ///          받은 결재: 요청자(기안) → 나(검토) → 김민준(승인) → 이시우(승인)
    private func line(for item: Item) -> [Step] {
        if let stored = lines[item.id] { return stored }
        let drafter = Step(who: item.requesterName, userId: item.isMine ? Self.viewerId : 30 + item.id, role: "기안",
                           state: "done", at: item.updatedAt)
        guard item.status != "DRAFT" else { return [drafter] }
        let first = item.isMine ? ("안율", 21) : ("홍길동", Self.viewerId)
        var steps = [
            Step(who: first.0, userId: first.1, role: "검토", state: "wait", at: "대기"),
            Step(who: "김민준", userId: 22, role: "승인", state: "wait", at: "대기"),
            Step(who: "이시우", userId: 23, role: "승인", state: "wait", at: "대기")
        ]
        switch item.status {
        case "APPROVED":
            for index in steps.indices { steps[index].state = "done"; steps[index].at = item.updatedAt }
        case "REJECTED":
            steps[0].state = "done"
            steps[0].at = item.updatedAt
        default:
            steps[0].state = "now"
            steps[0].at = "검토 중"
        }
        return [drafter] + steps
    }

    private func payload(for item: Item) -> [String: Any] {
        var fields: [String: String] = item.kind == "STAFFING"
            ? ["project": "Book-on", "type": "iOS 1명", "period": "2026.11 ~ 2026.12"]
            : ["type": "물품 구매", "project": item.id == 1 ? "Book-on" : "NativeLab", "useDate": "2026.10.20"]
        var details: [String: Any] = [:]
        if let draft = drafts[item.id] {
            let keys = ["비용 유형": "type", "프로젝트": "project", "사용 예정일": "useDate", "투입 기간": "period"]
            fields = Dictionary(draft.fields.compactMap { title, value in keys[title].map { ($0, value) } }) { $1 }
            details["fields"] = draft.fields.map { ["title": $0.0, "value": $0.1] }
        }
        let steps = line(for: item)
        var result: [String: Any] = [
            "id": String(item.id),
            "kind": Self.kindNames[item.kind] ?? "기타 내부 문서",
            "title": item.title,
            "status": Self.statusNames[item.status] ?? item.status,
            "amount": item.amount.map { "\($0)원" } ?? "",
            "amountValue": item.amount ?? 0,
            "reason": reason(for: item),
            "author": item.requesterName,
            "authorId": String(item.isMine ? Self.viewerId : 30 + item.id),
            "date": item.updatedAt,
            "line": steps.map { ["who": $0.who, "userId": $0.userId, "role": $0.role, "state": $0.state, "at": $0.at] },
            "files": item.id == 1
                ? [["id": "9", "url": "/uploads/9", "filename": "견적서_iPhone.pdf", "size": 1_200_000, "contentType": "application/pdf"]]
                : [] as [[String: Any]],
            "comments": (comments[item.id] ?? []).map {
                ["id": String($0.id), "who": $0.authorName, "whoId": "", "meta": "", "text": $0.body, "createdAt": $0.createdAt]
            },
            "received": steps.contains { $0.userId == Self.viewerId && $0.role != "기안" && ($0.state == "now" || $0.state == "wait") }
        ]
        if item.kind == "STAFFING" { result["amount"] = fields["period"] ?? "" }
        if !details.isEmpty { result["details"] = details }
        if let reason = rejectReasons[item.id] { result["rejectReason"] = reason }
        for (key, value) in fields { result[key] = value }
        return result
    }

    /// GET /approvals?box= — mine: 내가 올린 것, received: 내 차례 · 다음 차례, handled: 내가 처리한 것(서버처럼 내 기안 포함)
    func serverListJSON(box: String, cursor: String?, limit: Int) -> String {
        lock.lock()
        defer { lock.unlock() }
        let matched = storage.filter { item in
            let steps = line(for: item)
            switch box {
            case "mine": return item.isMine
            case "received": return steps.contains { $0.userId == Self.viewerId && ($0.state == "now" || $0.state == "wait") }
            default: return steps.contains { $0.userId == Self.viewerId && $0.state == "done" }
            }
        }
        .filter { item in cursor.flatMap(Int.init).map { item.id < $0 } ?? true }
        .sorted { $0.id > $1.id }
        let page = Array(matched.prefix(limit))
        let next: Any = matched.count > limit ? page.last.map { String($0.id) } ?? NSNull() : NSNull()
        return Self.json(["items": page.map(payload), "nextCursor": next])
    }

    func serverDetailJSON(id: Int) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let item = storage.first(where: { $0.id == id }) else { return nil }
        let steps = line(for: item)
        guard item.isMine || steps.contains(where: { $0.userId == Self.viewerId }) else { return nil }
        return Self.json(payload(for: item))
    }

    enum DecideError: Error { case notFound, notMyTurn, invalidState, missingReason }

    /// POST /approvals/{id}/approve · reject — 내 차례(now)인 단계만 처리해요.
    func decide(id: Int, approve: Bool, reason: String?, now: Date = Date()) -> Result<String, DecideError> {
        lock.lock()
        defer { lock.unlock() }
        guard let index = storage.firstIndex(where: { $0.id == id }) else { return .failure(.notFound) }
        guard ["PENDING", "IN_REVIEW"].contains(storage[index].status) else { return .failure(.invalidState) }
        var steps = line(for: storage[index])
        guard let mine = steps.firstIndex(where: { $0.userId == Self.viewerId && $0.state == "now" }) else {
            return .failure(.notMyTurn)
        }
        let stamp = ISO8601DateFormatter().string(from: now)
        steps[mine].state = "done"
        steps[mine].at = stamp
        if approve {
            if let next = steps.firstIndex(where: { $0.state == "wait" }) {
                steps[next].state = "now"
                steps[next].at = "검토 중"
                storage[index].status = "IN_REVIEW"
            } else {
                storage[index].status = "APPROVED"
            }
        } else {
            guard let reason, !reason.trimmingCharacters(in: .whitespaces).isEmpty else { return .failure(.missingReason) }
            storage[index].status = "REJECTED"
            rejectReasons[id] = reason
        }
        storage[index].updatedAt = stamp
        lines[id] = steps
        return .success(Self.json(["id": String(id), "status": Self.statusNames[storage[index].status] ?? ""]))
    }

    /// POST /approvals/{id}/cancel — 내가 올린 작성 중 · 대기 · 검토 중 결재만
    func cancel(id: Int) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let index = storage.firstIndex(where: { $0.id == id && $0.isMine }),
              ["DRAFT", "PENDING", "IN_REVIEW"].contains(storage[index].status) else { return nil }
        lines[id] = line(for: storage[index])
        storage[index].status = "CANCELLED"
        return Self.json(["id": String(id), "status": "취소"])
    }

    /// POST /approvals/{id}/comments — `{id, who, whoId, meta, text, createdAt}`
    func serverComment(id: Int, text: String, now: Date = Date()) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard storage.contains(where: { $0.id == id }) else { return nil }
        nextCommentId += 1
        let comment = Comment(id: nextCommentId, authorName: "홍길동", body: text, createdAt: ISO8601DateFormatter().string(from: now))
        comments[id, default: []].append(comment)
        return Self.json([
            "id": String(comment.id), "who": comment.authorName, "whoId": String(Self.viewerId),
            "meta": "NativeOps", "text": text, "createdAt": comment.createdAt
        ])
    }

    private func reason(for item: Item) -> String {
        if let draft = drafts[item.id] { return draft.reason }
        switch item.id {
        case 1: return "iOS 실기기 테스트용 iPhone 1대가 필요해요. 기존 기기는 OS 지원이 끝났어요."
        case 11: return "출시 전 QA와 위젯 기능 개발이 겹쳐서 iOS 인원이 1명 더 필요해요."
        default: return "\(item.title) 진행을 위해 요청해요."
        }
    }

    private static func json(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: 05-5 · 05-6 작성 · 제출

    enum CreateError: Error { case invalid(String) }

    /// POST /approvals — 서버처럼 검증하고, 제출이면 결재선(안율 → 김민준 → 이시우)을 만들어 바로 '검토 중'
    func create(_ body: [String: Any], now: Date = Date()) -> Result<String, CreateError> {
        let names = Self.kindNames.reduce(into: [String: String]()) { $0[$1.value] = $1.key }
        guard let kindName = body["kind"] as? String, let kind = names[kindName] else {
            return .failure(.invalid("지원하지 않는 결재 문서 유형입니다."))
        }
        let title = (body["title"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        let reason = body["reason"] as? String ?? ""
        let isDraft = (body["status"] as? String) == "작성 중"
        if !isDraft {
            if title.isEmpty { return .failure(.invalid("결재 제목을 입력해주세요.")) }
            if kind == "STAFFING", (body["staff"] as? [String: Any] ?? [:]).isEmpty {
                return .failure(.invalid("지원할 직군과 인원을 입력해주세요."))
            }
            if ["PROJECT_REQUEST", "PROJECT_APPROVAL", "OPERATION_REQUEST", "ETC"].contains(kind), reason.trimmingCharacters(in: .whitespaces).isEmpty {
                return .failure(.invalid("요청 사유를 입력해주세요."))
            }
        }
        let amount = body["amount"] as? Int ?? 0
        let fields = ((body["details"] as? [String: Any])?["fields"] as? [[String: String]] ?? [])
            .map { ($0["title"] ?? "", $0["value"] ?? "") }
        lock.lock()
        defer { lock.unlock() }
        nextDocumentId += 1
        let id = nextDocumentId
        storage.append(Item(
            id: id, kind: kind, title: title, amount: kind == "STAFFING" || amount == 0 ? nil : amount,
            status: isDraft ? "DRAFT" : "IN_REVIEW", requesterName: "옥물결", requesterDepartment: "Design",
            summary: nil, updatedAt: ISO8601DateFormatter().string(from: now), isMine: true
        ))
        drafts[id] = (fields, reason)
        return .success(Self.json(["id": String(id), "status": isDraft ? "작성 중" : "검토 중"]))
    }

    // MARK: 결재 수정

    enum UpdateError: Error { case forbidden, invalid(String) }

    /// PATCH /approvals/{id} — 서버처럼 작성 중 · 반려된 내 결재만, 모르는 항목(kind 등)은 422.
    /// status 결재 대기면 결재선을 새로 만들어 '검토 중', 작성 중이면 기안만 남겨요. 응답은 상세 한 건.
    func update(id: Int, body: [String: Any], now: Date = Date()) -> Result<String, UpdateError> {
        let allowed: Set<String> = [
            "title", "type", "amount", "status", "project", "projectId", "useDate", "reason", "files", "staff",
            "period", "details", "schedule", "budget", "personnel", "costType", "templateSlug"
        ]
        if let unknown = body.keys.first(where: { !allowed.contains($0) }) {
            return .failure(.invalid("\(unknown): Extra inputs are not permitted"))
        }
        lock.lock()
        guard let index = storage.firstIndex(where: { $0.id == id && $0.isMine }),
              ["DRAFT", "REJECTED"].contains(storage[index].status) else {
            lock.unlock()
            return .failure(.forbidden)
        }
        let status = body["status"] as? String
        guard status == nil || status == "작성 중" || status == "결재 대기" else {
            lock.unlock()
            return .failure(.invalid("결재 상태는 작성 중 또는 결재 제출만 설정할 수 있습니다."))
        }
        let title = (body["title"] as? String ?? storage[index].title).trimmingCharacters(in: .whitespaces)
        let reason = body["reason"] as? String ?? reason(for: storage[index])
        if status == "결재 대기" {
            let kind = storage[index].kind
            let failure: String? = title.isEmpty ? "결재 제목을 입력해주세요."
                : kind == "STAFFING" && (body["staff"] as? [String: Any] ?? [:]).isEmpty ? "지원할 직군과 인원을 입력해주세요."
                : ["PROJECT_REQUEST", "OPERATION_REQUEST", "ETC"].contains(kind) && reason.trimmingCharacters(in: .whitespaces).isEmpty ? "요청 사유를 입력해주세요."
                : nil
            if let failure {
                lock.unlock()
                return .failure(.invalid(failure))
            }
        }
        storage[index].title = title
        if let amount = body["amount"] as? Int { storage[index].amount = storage[index].kind == "STAFFING" || amount == 0 ? nil : amount }
        let fields = ((body["details"] as? [String: Any])?["fields"] as? [[String: String]])?
            .map { ($0["title"] ?? "", $0["value"] ?? "") } ?? drafts[id]?.fields ?? []
        drafts[id] = (fields, reason)
        storage[index].updatedAt = ISO8601DateFormatter().string(from: now)
        if let status {
            storage[index].status = status == "결재 대기" ? "IN_REVIEW" : "DRAFT"
            lines[id] = nil
            rejectReasons[id] = nil
        }
        lock.unlock()
        return serverDetailJSON(id: id).map { .success($0) } ?? .failure(.forbidden)
    }
}
