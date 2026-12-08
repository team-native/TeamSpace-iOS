import Foundation

/// 하단 탭 (Figma 04-1 TabBar) — 웹 헤더처럼 커뮤니티를 탭으로, 결재는 내 공간 안으로
enum MainTab: String, CaseIterable, Identifiable {
    case home
    case finance
    case community
    case documents
    case workspace

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "홈"
        case .finance: return "재무"
        case .community: return "커뮤니티"
        case .documents: return "문서함"
        case .workspace: return "내 공간"
        }
    }

    var icon: TSIcon {
        switch self {
        case .home: return .tabHome
        case .finance: return .tabFinance
        case .community: return .tabCommunity
        case .documents: return .tabDocuments
        case .workspace: return .tabWorkspace
        }
    }

    /// 재무 탭은 FA · Admin 에게만 보여요.
    static func visible(for user: AuthUser) -> [MainTab] {
        allCases.filter { $0 != .finance || user.can(.viewFinanceSummary) }
    }

    var tabBarItem: TSTabBarItem {
        TSTabBarItem(id: rawValue, title: title, icon: icon)
    }
}
