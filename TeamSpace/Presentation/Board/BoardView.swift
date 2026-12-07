import SwiftUI

/// 10-1 팀 게시판 (Figma 수정본) — 검색 · 기간 · 분류 · 고정 공지 · 게시글 · 인기글 · 운영 제안 · 내 기록
/// 커뮤니티 탭 첫 화면으로 쓸 때는 웹 /inhouse/community 처럼 위에 메뉴 카드가 붙어요.
struct BoardView: View {
    @State private var viewModel: BoardViewModel
    @State private var isShowingPeriodSheet = false
    private let onNavigate: (AppRoute) -> Void
    private let isCommunityRoot: Bool

    @Environment(\.dismiss) private var dismiss

    init(viewModel: BoardViewModel, onNavigate: @escaping (AppRoute) -> Void, isCommunityRoot: Bool = false) {
        _viewModel = State(initialValue: viewModel)
        self.onNavigate = onNavigate
        self.isCommunityRoot = isCommunityRoot
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                if isCommunityRoot {
                    CommunityHeader()
                    CommunityMenuStrip(selection: .board, onNavigate: onNavigate)
                }
                BoardSearchEntry { onNavigate(.boardSearch) }
                BoardPeriodBar(
                    selection: viewModel.period,
                    onSelect: { viewModel.selectPeriod($0) },
                    onCustom: { isShowingPeriodSheet = true }
                )
                if !isCommunityRoot {
                    WorkspacePageTitle(title: "함께 나누는 생각이\n팀을 더 나아지게 해요.")
                }
                BoardInquiryBanner { onNavigate(.inquiryCompose(.blank)) }
                content
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, isCommunityRoot ? Spacing.tabBarInset + 40 : 96)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if !isCommunityRoot {
                TSNavigationBar(title: "팀 게시판", onBack: { dismiss() })
                    .padding(.horizontal, Spacing.screen)
                    .padding(.bottom, Spacing.sm)
                    .background(Color.tsBackground)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            BoardWriteButton { onNavigate(.postCompose) }
                .padding(.trailing, Spacing.screen)
                .padding(.bottom, isCommunityRoot ? Spacing.tabBarInset - Spacing.md : Spacing.lg)
        }
        .sheet(isPresented: $isShowingPeriodSheet) {
            BoardPeriodSheet(period: viewModel.period) { viewModel.selectPeriod($0) }
                .presentationDetents([.height(400)])
        }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            LoadingSkeletonView()
        case .empty, .forbidden:
            InfoBanner(message: "게시판을 볼 수 있는 권한이 없어요.", icon: .lock, style: .muted)
        case .failed(let error):
            ErrorStateView(message: error.userMessage) { Task { await viewModel.load() } }
        case .loaded(let board):
            BoardListHeader(
                inquiryCount: viewModel.inquiryCount,
                sort: viewModel.sort,
                onOpenInquiries: { onNavigate(.myInquiries) },
                onSort: { viewModel.selectSort($0) }
            )
            BoardFilterBar(selection: viewModel.filter) { viewModel.selectFilter($0) }
            posts
            if !viewModel.popularPosts.isEmpty {
                PopularPostsCard(
                    posts: viewModel.popularPosts,
                    rangeText: viewModel.popularRangeText,
                    onOpen: { onNavigate(.postDetail(id: $0.id)) },
                    onShowMore: { viewModel.showPopular() }
                )
            }
            BoardProposalCard(
                onWrite: { onNavigate(.proposalCompose) },
                onBrowse: { onNavigate(.proposals) }
            )
            if let records = board.myRecord {
                WorkspaceRecordsCard(records: records, onOpen: onNavigate)
            }
        }
    }

    @ViewBuilder
    private var posts: some View {
        if !viewModel.pinnedNotices.isEmpty {
            PinnedNoticeCard(notices: viewModel.pinnedNotices) { onNavigate(.noticeDetail(id: $0.id)) }
        }
        if let message = viewModel.emptyMessage {
            InfoBanner(message: message, icon: .search, style: .muted)
        }
        if viewModel.isLoadingPosts && viewModel.posts.isEmpty {
            LoadingSkeletonView(message: "게시글을 불러오는 중이에요")
        }
        ForEach(viewModel.posts) { post in
            BoardPostCard(post: post) { onNavigate(.postDetail(id: post.id)) }
        }
        // 아래에 인기글 · 제안 · 기록 카드가 있어 자동으로 이어 붙이지 않고 버튼으로 더 불러와요.
        LoadMoreFooter(paging: viewModel.paging, loadsAutomatically: false, moreTitle: "게시글 더 보기") {
            Task { await viewModel.loadMore() }
        }
    }
}

#Preview {
    NavigationStack {
        BoardView(viewModel: DIContainer.preview().makeBoardViewModel(), onNavigate: { _ in })
    }
}
