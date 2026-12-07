import SwiftUI

/// 커뮤니티 네 곳 — 이름 · 설명 · 아이콘은 웹 CommunityShell 과 같음
enum CommunityMenu: String, CaseIterable, Identifiable {
    case board
    case proposals
    case inquiry
    case notices

    var id: String { rawValue }

    var title: String {
        switch self {
        case .board: return "게시판"
        case .proposals: return "운영 제안"
        case .inquiry: return "문의·건의"
        case .notices: return "공지"
        }
    }

    var detail: String {
        switch self {
        case .board: return "팀 이야기 나누기"
        case .proposals: return "운영을 바꿀 아이디어"
        case .inquiry: return "운영진에게 묻기"
        case .notices: return "운영진 소식 모아 보기"
        }
    }

    var icon: TSIcon {
        switch self {
        case .board: return .message
        case .proposals: return .lightbulb
        case .inquiry: return .questionCircle
        case .notices: return .megaphone
        }
    }

    var route: AppRoute {
        switch self {
        case .board: return .board
        case .proposals: return .proposals
        case .inquiry: return .myInquiries
        case .notices: return .notices
        }
    }
}

/// 커뮤니티 탭 제목
struct CommunityHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("커뮤니티")
                .tsFont(.title3)
                .foregroundStyle(Color.tsInk)
                .accessibilityAddTraits(.isHeader)
            Text("팀 이야기부터 운영 제안, 문의, 공지까지 한곳에서 봐요.")
                .tsFont(.footnote)
                .foregroundStyle(Color.tsInk2)
        }
        .padding(.top, Spacing.md)
    }
}

/// 웹 커뮤니티 메뉴 카드 — 지금 보고 있는 곳만 아이콘을 채워요.
struct CommunityMenuStrip: View {
    let selection: CommunityMenu
    let onNavigate: (AppRoute) -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(CommunityMenu.allCases) { menu in
                let isSelected = menu == selection
                Button {
                    if !isSelected { onNavigate(menu.route) }
                } label: {
                    VStack(spacing: Spacing.sm) {
                        menu.icon.sized(.lg, weight: .medium)
                            .foregroundStyle(isSelected ? Color.tsSurface : Color.tsInk3)
                            .frame(width: 36, height: 36)
                            .background(isSelected ? Color.tsInk : Color.tsSurface2, in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                        Text(menu.title)
                            .tsFont(isSelected ? .captionBold : .captionMedium)
                            .foregroundStyle(isSelected ? Color.tsInk : Color.tsInk2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(menu.title)
                .accessibilityHint(menu.detail)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

#Preview {
    VStack(alignment: .leading) {
        CommunityHeader()
        CommunityMenuStrip(selection: .board, onNavigate: { _ in })
    }
    .padding()
    .background(Color.tsBackground)
}
