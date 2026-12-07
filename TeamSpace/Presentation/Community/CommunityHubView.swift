import SwiftUI

/// 커뮤니티 탭 첫 화면 — 웹 /inhouse/community 메뉴 카드와 같은 네 곳 (게시판 · 운영 제안 · 문의·건의 · 공지)
struct CommunityHubView: View {
    let user: AuthUser
    let onNavigate: (AppRoute) -> Void

    private let columns = [GridItem(.flexible(), spacing: Spacing.md), GridItem(.flexible(), spacing: Spacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("커뮤니티")
                        .tsFont(.title3)
                        .foregroundStyle(Color.tsInk)
                        .accessibilityAddTraits(.isHeader)
                    Text("팀 이야기부터 운영 제안, 문의, 공지까지 한곳에서 봐요.")
                        .tsFont(.footnote)
                        .foregroundStyle(Color.tsInk2)
                }
                .frame(minHeight: 44, alignment: .leading)
                .padding(.top, Spacing.xs)
                LazyVGrid(columns: columns, spacing: Spacing.md) {
                    ForEach(CommunityMenu.allCases) { menu in
                        Button { onNavigate(menu.route) } label: { CommunityMenuCard(menu: menu) }
                            .buttonStyle(.plain)
                    }
                }
                CommunityQuickActions(onNavigate: onNavigate)
                if user.can(.answerInquiry) {
                    InquiryInboxShortcut { onNavigate(.inquiryInbox) }
                }
                WorkspacePrivacyNote()
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.tabBarInset)
        }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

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

private struct CommunityMenuCard: View {
    let menu: CommunityMenu

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            IconTile(icon: menu.icon, iconSize: .xl, tileSize: 40, tint: .tsInk2, background: .tsSurface2)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(menu.title)
                    .tsFont(.calloutBold)
                    .foregroundStyle(Color.tsInk)
                Text(menu.detail)
                    .tsFont(.caption)
                    .foregroundStyle(Color.tsInk3)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(menu.detail)
    }
}

/// 바로 쓰기 — 글쓰기 · 문의 남기기 · 운영 제안 쓰기
private struct CommunityQuickActions: View {
    let onNavigate: (AppRoute) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("바로 쓰기")
                .tsFont(.captionBold)
                .foregroundStyle(Color.tsInk3)
                .padding(.leading, Spacing.xs)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                row("게시글 쓰기", route: .postCompose)
                TSDivider()
                row("문의 · 건의 남기기", route: .inquiryCompose(.blank))
                TSDivider()
                row("운영 제안 쓰기", route: .proposalCompose)
            }
            .padding(.horizontal, 18)
            .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
    }

    private func row(_ title: String, route: AppRoute) -> some View {
        Button { onNavigate(route) } label: {
            HStack {
                Text(title)
                    .tsFont(.calloutBold)
                    .foregroundStyle(Color.tsInk)
                Spacer()
                TSIcon.plus.sized(.base, weight: .semibold)
                    .foregroundStyle(Color.tsPrimary)
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 문의 담당자에게만 — 받은 문의로 바로 가기
private struct InquiryInboxShortcut: View {
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Spacing.md) {
                IconTile(icon: .mailOutline, iconSize: .lg, tileSize: 38)
                Text("문의 받은함")
                    .tsFont(.calloutBold)
                    .foregroundStyle(Color.tsInk)
                Spacer()
                TSIcon.chevronRight.sized(.base)
                    .foregroundStyle(Color.tsInk3)
            }
            .padding(Spacing.lg)
            .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        CommunityHubView(user: AuthUser(id: 1, name: "옥물결", roles: [.member]), onNavigate: { _ in })
    }
}
