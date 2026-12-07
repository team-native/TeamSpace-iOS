import Foundation

/// GET /dashboard/home — 02-1 홈 한 화면에 필요한 요약
struct DashboardHome: Equatable, Sendable {
    /// 오늘 확인할 일 (결재 대기 등)
    let todayTaskCount: Int
    let unreadNotificationCount: Int
    let latestNotification: DashboardNotificationPreview?
    /// 재정 권한이 없으면 nil
    let finance: FinanceSummary?
    let contracts: ContractSummary?
    let projects: [ProjectProgress]
    let schedules: [ScheduleItem]
    let notices: [NoticePreview]
}

struct DashboardNotificationPreview: Equatable, Sendable {
    let type: NotificationType
    let title: String
    let subtitle: String
    let createdAt: Date
}

/// 진행 중인 프로젝트
struct ProjectProgress: Equatable, Identifiable, Sendable {
    let id: Int
    let name: String
    let memberCount: Int
    /// 서버 `due` · 기간이 없으면 nil
    let dueDate: Date?
    /// 0~100
    let progress: Int
}

/// 주요 일정
struct ScheduleItem: Equatable, Identifiable, Sendable {
    let id: Int
    let title: String
    /// 예) 온라인 · 내부 운영 플랫폼
    let place: String
    let startsAt: Date
}

enum NoticeCategory: String, UnknownCaseDecodable, Encodable, Hashable, Sendable {
    case finance = "FINANCE"
    case rule = "RULE"
    case notice = "NOTICE"
    case unknown = "UNKNOWN"

    static let unknownCase: NoticeCategory = .unknown
}

/// 지금 팀이 알아야 할 것들
struct NoticePreview: Equatable, Identifiable, Sendable {
    let id: Int
    let category: NoticeCategory
    let title: String
    let updatedAt: Date
    var isPinned = false
    /// 필독
    var isImportant = false

    /// 홈 공지 — 고정 · 필독을 먼저, 그다음 최근순으로 5개 (웹 홈과 같아요)
    static let homeLimit = 5

    static func forHome(_ notices: [NoticePreview]) -> [NoticePreview] {
        let indexed = notices.enumerated().map { ($0.offset, $0.element) }
        return indexed.sorted { lhs, rhs in
            let left = lhs.1.isPinned || lhs.1.isImportant
            let right = rhs.1.isPinned || rhs.1.isImportant
            return left != right ? left : lhs.0 < rhs.0
        }
        .prefix(homeLimit)
        .map(\.1)
    }
}
