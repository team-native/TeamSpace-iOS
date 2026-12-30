import Foundation

/// 규칙 분류
enum RuleCategory: String, UnknownCaseDecodable, Encodable, Hashable, CaseIterable, Sendable {
    case operation = "OPERATION"   // 운영
    case people = "PEOPLE"         // 인사·조직
    case project = "PROJECT"       // 프로젝트
    case finance = "FINANCE"       // 재정
    case unknown = "UNKNOWN"

    static let unknownCase: RuleCategory = .unknown
    static let selectable: [RuleCategory] = [.operation, .people, .project, .finance]
}

/// 규칙 시행 상태
enum RuleStatus: String, UnknownCaseDecodable, Encodable, Hashable, Sendable {
    case active = "ACTIVE"         // 시행 중
    case scheduled = "SCHEDULED"   // 시행 예정
    case unknown = "UNKNOWN"

    static let unknownCase: RuleStatus = .unknown
}

/// 09-1 규칙 목록 한 건
struct RuleSummary: Equatable, Identifiable, Sendable {
    /// 문서함 slug 와 같아요.
    let id: String
    let title: String
    let category: RuleCategory
    /// 담당 부서
    let department: String
    /// 예) "v1.3"
    let version: String
    let status: RuleStatus
    let effectiveAt: Date
    let revisedAt: Date
    /// 꼭 읽어야 하는 중요 개정
    let isImportant: Bool
    /// 읽음 확인을 했는지
    var isAcknowledged: Bool
    /// 이번 개정 요약 (예: "검토 기한 3주 → 2주")
    let changeSummary: String?
    var revisionCount: Int

    /// 최근 30일 안에 개정됐는지
    func isRecentlyRevised(now: Date = Date()) -> Bool {
        now.timeIntervalSince(revisedAt) <= 30 * 86_400
    }
}

/// 조항 한 개
struct RuleArticle: Equatable, Identifiable, Sendable {
    /// 제 N 조
    let number: Int
    let title: String
    let body: String
    /// 이번 개정에서 바뀐 조항
    let isRevised: Bool
    /// 바뀐 점 (예: "검토 기한 3주 → 2주로 단축")
    let changeNote: String?
    /// 09-4 개정 전후 비교 — 바뀐 조항에만 있어요.
    var comparison: RuleArticleComparison? = nil

    var id: Int { number }
}

/// 09-4 바뀐 조항의 이전 본문 · 핵심 변경 · 사유
struct RuleArticleComparison: Equatable, Sendable {
    /// 배지 (예: "검토 기한 단축")
    let label: String
    let previousBody: String
    /// 핵심 변경 (예: "3주 → 2주")
    let highlight: String
    let reason: String?
}

/// 09-3 변경 내역 한 건
struct RuleRevision: Equatable, Identifiable, Sendable {
    let version: String
    let revisedAt: Date
    /// 예) "제2조 검토 기한 3주 → 2주"
    let summary: String
    let department: String
    let author: String

    var id: String { version }
}

/// 09-2 규칙 상세
struct RuleDetail: Equatable, Sendable {
    var rule: RuleSummary
    let articles: [RuleArticle]
    var acknowledgedAt: Date?
    /// 09-3 변경 내역 — 최신 버전이 먼저
    var revisions: [RuleRevision] = []
    /// 개정 화면을 채울 서버 원문 — 요약(copy) · 분류 글자(category)
    var summaryText = ""
    var categoryText = ""
    /// 문서 종류 — 가이드처럼 규칙이 아닌 문서도 같은 상세 화면으로 열어요.
    var documentType: LibraryCategory = .rule
    /// 원본 파일 (엑셀 · PDF 등)
    var file: FileAttachment? = nil

    /// 제N조 형식으로 보여줄 문서 (운영 규칙 · 재무)
    var isRule: Bool { documentType == .rule || documentType == .finance }

    /// 09-4 "v1.2 → v1.3" 의 이전 버전
    var previousVersion: String? {
        revisions.first { $0.version != rule.version }?.version
    }

    var changedArticles: [RuleArticle] { articles.filter { $0.comparison != nil } }
    var unchangedArticles: [RuleArticle] { articles.filter { $0.comparison == nil } }
}

extension RuleSummary {
    /// 서버 규정(`GET /rules`)에서 온 규칙 id 앞머리 — 문서함(`/docs`) slug 와 구분해요.
    static let serverRulePrefix = "rule:"

    /// 서버 규정은 앱에서 개정 · 읽음 기록 API 가 없어요. (개정은 서버 데이터로만)
    static func isServerRule(id: String) -> Bool { id.hasPrefix(serverRulePrefix) }
}
