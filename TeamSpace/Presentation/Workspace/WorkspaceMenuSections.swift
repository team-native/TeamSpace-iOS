import SwiftUI

/// 07-3 프로필 — 미모티콘 · 이름 · 소속 · 프로필 편집
struct WorkspaceMenuProfileCard: View {
    let name: String
    let affiliation: String?
    var photo: ProfilePhoto?
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            AvatarView(size: 45, photo: photo)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("\(name) 님")
                    .tsFont(.subheadline)
                    .foregroundStyle(Color.tsInk)
                if let affiliation {
                    Text(affiliation)
                        .tsFont(.caption)
                        .foregroundStyle(Color.tsInk3)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: Spacing.sm)
            Button("프로필 편집", action: onEdit)
                .tsFont(.captionBold)
                .foregroundStyle(Color.tsOnPrimary)
                .padding(.horizontal, Spacing.md + Spacing.xxxs)
                .frame(minHeight: 33)
                .background(Color.tsPrimary, in: Capsule())
                .buttonStyle(.plain)
        }
        .padding(Spacing.lg)
        .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// 07-3 나에게 온 결재 요청 — 위쪽은 결재 목록으로, 아래 한 건은 결재 상세로
struct ReceivedApprovalCard: View {
    let count: Int
    let latest: ApprovalItem?
    let onOpenTab: () -> Void
    let onOpenItem: (ApprovalItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Button(action: onOpenTab) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text("나에게 온 결재 요청")
                            .tsFont(.footnoteBold)
                            .foregroundStyle(Color.tsPrimary)
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.xxs) {
                            Text("\(count)")
                                .tsFont(.title1)
                                .foregroundStyle(Color.tsInk)
                            Text(count == 0 ? "건 · 지금은 확인할 요청이 없어요" : "건이 확인을 기다려요")
                                .tsFont(.footnoteMedium)
                                .foregroundStyle(Color.tsInk2)
                        }
                    }
                    Spacer()
                    IconTile(icon: .tabApproval, iconSize: .lg, tileSize: 42, tint: .tsOnPrimary, background: .tsPrimary, isCircle: true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("결재 목록으로 이동")
            if let latest {
                Button { onOpenItem(latest) } label: { ReceivedApprovalRow(item: latest) }
                    .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(Color.tsPrimarySoft, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

private struct ReceivedApprovalRow: View {
    let item: ApprovalItem

    var body: some View {
        HStack(spacing: Spacing.sm + Spacing.xxxs) {
            AvatarView(size: 30)
            VStack(alignment: .leading, spacing: Spacing.xxxs) {
                Text(item.title)
                    .tsFont(.footnoteBold)
                    .foregroundStyle(Color.tsInk)
                    .lineLimit(1)
                Text("\(item.requesterText) · \(TSFormat.relative(item.updatedAt))")
                    .tsFont(.caption2)
                    .foregroundStyle(Color.tsInk3)
            }
            Spacer(minLength: Spacing.sm)
            TSIcon.chevronRight.sized(.base)
                .foregroundStyle(Color.tsInk3)
        }
        .padding(Spacing.md + Spacing.xxxs)
        .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 07-3 메뉴 묶음 — 내 업무 · 팀 · 운영 관리. 게시판 · 문의 · 공지는 커뮤니티 탭으로 옮겼어요.
struct WorkspaceMenuGroup: Identifiable, Equatable {
    struct Row: Equatable {
        let title: String
        let route: AppRoute
    }

    let title: String
    let rows: [Row]

    var id: String { title }

    static func groups(for user: AuthUser) -> [WorkspaceMenuGroup] {
        var groups = [
            WorkspaceMenuGroup(title: "내 업무", rows: [
                Row(title: "결재", route: .approvals),
                Row(title: "업무 대시보드", route: .workspaceDashboard),
                Row(title: "일정", route: .workspaceSchedules),
                Row(title: "참여 프로젝트", route: .workspaceProjects),
                Row(title: "내 활동", route: .workspaceActivity)
            ]),
            WorkspaceMenuGroup(title: "팀", rows: [
                Row(title: "전체 프로젝트", route: .workspaceProjectList),
                Row(title: "팀원 소개", route: .memberDirectory),
                Row(title: "Native 연혁", route: .nativeHistory)
            ])
        ]
        if user.can(.viewPayouts) {
            // 웹 프로필 메뉴 "지급 요청" (FA · Admin · Founder)
            groups[0] = WorkspaceMenuGroup(title: "내 업무", rows: groups[0].rows + [Row(title: "지급 요청", route: .payouts)])
        }
        var admin: [Row] = []
        if user.can(.answerInquiry) { admin.append(Row(title: "문의 받은함", route: .inquiryInbox)) }
        if user.can(.handleReports) { admin.append(Row(title: "신고 관리", route: .reportList)) }
        if user.can(.approveSignups) { admin.append(Row(title: "가입 요청", route: .signupRequests)) }
        if user.can(.manageMembers) { admin.append(Row(title: "멤버 관리", route: .memberAdmin)) }
        if user.can(.manageFinancePermissions) { admin.append(Row(title: "재정 권한", route: .financePermissions)) }
        if user.can(.manageBankImports) {
            admin.append(Row(title: "은행 거래", route: .bankImports))
            admin.append(Row(title: "재무 설정", route: .financeSettings))
        }
        if !admin.isEmpty {
            groups.append(WorkspaceMenuGroup(title: "운영 관리", rows: admin))
        }
        return groups
    }
}

/// 07-3 메뉴 한 묶음 — 작은 제목 + 흰 카드 안 줄 목록
struct WorkspaceMenuList: View {
    let group: WorkspaceMenuGroup
    let onNavigate: (AppRoute) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(group.title)
                .tsFont(.captionBold)
                .foregroundStyle(Color.tsInk3)
                .padding(.leading, Spacing.xs)
                .padding(.top, Spacing.xs)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(group.rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { TSDivider() }
                    Button { onNavigate(row.route) } label: {
                        HStack {
                            Text(row.title)
                                .tsFont(.calloutBold)
                                .foregroundStyle(Color.tsInk)
                            Spacer()
                            TSIcon.chevronRight.sized(.base)
                                .foregroundStyle(Color.tsInk3)
                        }
                        .frame(minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
    }
}

/// 07-3 하단 — 익명 활동 안내
struct WorkspacePrivacyNote: View {
    var body: some View {
        HStack(spacing: Spacing.sm) {
            TSIcon.lock.sized(.sm)
                .foregroundStyle(Color.tsInk3)
                .accessibilityHidden(true)
            Text("익명 게시글 · 문의의 작성자 정보는 나에게만 보여요.")
                .tsFont(.caption2)
                .foregroundStyle(Color.tsInk3)
        }
        .padding(.horizontal, Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 37, alignment: .leading)
        .background(Color.tsSurface2, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
    }
}
