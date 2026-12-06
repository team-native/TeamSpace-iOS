import Foundation

/// POST /approvals — 작성 · 임시 저장 · 제출할 결재 문서
struct DocumentDraft: Equatable, Sendable {
    let kind: ApprovalKind
    let title: String
    /// 비용 승인만 금액이 있어요.
    let amount: Int?
    /// 화면에 그대로 보여줄 항목 (비용 유형 · 프로젝트 · 사용 예정일 …)
    let fields: [ApprovalField]
    let reason: String
    /// 첨부 파일 이름 (업로드 API 가 생기면 파일 ID 로 바꿔요)
    let attachmentNames: [String]
    /// 연결 프로젝트 id(정수). 서버가 프로젝트 PM 을 결재선에 넣어요. 고르지 않았거나 숫자 id 가 아니면 nil
    var projectId: Int? = nil
}

/// 결재 작성에서 고르는 프로젝트 — GET /projects 의 이름과 id
struct ApprovalProjectOption: Equatable, Hashable, Sendable {
    let id: String
    let name: String

    /// 서버 projectId 는 정수 또는 null 만 받아요. slug 같은 값이면 보내지 않아요.
    var serverId: Int? { Int(id) }

    static func options(from projects: [ProjectSummary]) -> [ApprovalProjectOption] {
        var seen = Set<String>()
        return projects
            .map { ApprovalProjectOption(id: $0.id, name: $0.name.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.name.isEmpty && seen.insert($0.name).inserted }
    }
}

extension Array where Element == ApprovalProjectOption {
    func serverId(named name: String) -> Int? {
        first { $0.name == name }?.serverId
    }
}

/// 비용 유형 (05-6a)
enum ExpenseType: String, CaseIterable, Hashable, Sendable {
    case purchase = "물품 구매"
    case subscription = "도구 · 구독"
    case external = "외부 비용"
    case education = "교육 · 행사"
    case etc = "기타"
}

/// 프로젝트 인력 지원 직군 (05-6)
enum StaffingRole: String, CaseIterable, Hashable, Sendable {
    case iOS = "iOS"
    case frontend = "FE"
    case backend = "BE"
    case design = "Design"
    case pm = "PM"
}
