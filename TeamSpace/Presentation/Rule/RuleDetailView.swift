import SwiftUI

/// 09-2 문서 상세 · 규칙 — 조항 칩을 누르면 그 조항으로 이동해요.
/// "N건 보기"는 09-3 변경 내역 시트, 바뀐 조항의 "전후 비교 보기"는 09-4로 가요.
struct RuleDetailView: View {
    @State private var viewModel: RuleDetailViewModel
    private let onNavigate: (AppRoute) -> Void

    @State private var isShowingRevisions = false
    @Environment(\.dismiss) private var dismiss

    /// Admin — 규칙 개정 · 원본 파일 올리기
    private let canEdit: Bool

    init(viewModel: RuleDetailViewModel, canEdit: Bool = false, onNavigate: @escaping (AppRoute) -> Void) {
        self.canEdit = canEdit
        _viewModel = State(initialValue: viewModel)
        self.onNavigate = onNavigate
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    content(proxy: proxy)
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            TSNavigationBar(title: viewModel.detail?.isRule == false ? "문서" : "규칙", onBack: { dismiss() }) {
                // 개정하면 종류가 RULE 로 저장돼서 운영 규칙만 고칠 수 있어요.
                if canEdit, let detail = viewModel.detail, detail.documentType == .rule {
                    CircleIconButton(icon: .pencil, accessibilityLabel: "규칙 개정", background: .tsSurface, hasBorder: true) {
                        onNavigate(.ruleEdit(id: detail.rule.id))
                    }
                }
            }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.sm)
                .background(Color.tsBackground)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if viewModel.detail != nil {
                RuleReadBar(
                    text: viewModel.readingText,
                    isAcknowledged: viewModel.isAcknowledged,
                    isLoading: viewModel.isAcknowledging,
                    onAcknowledge: { Task { await viewModel.acknowledge() } }
                )
            }
        }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isShowingRevisions) {
            RuleRevisionSheet(revisions: viewModel.detail?.revisions ?? [])
                .presentationDetents([.height(420)])
        }
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
        .alert(viewModel.errorMessage ?? "", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func content(proxy: ScrollViewProxy) -> some View {
        switch viewModel.state {
        case .idle, .loading:
            LoadingSkeletonView(message: "내용을 불러오는 중이에요", count: 2)
        case .empty, .forbidden:
            AccessDeniedView(
                onInquire: { onNavigate(.inquiryCompose(.accessRequest)) },
                onBack: { dismiss() }
            )
        case .failed(let error):
            ErrorStateView(message: error.userMessage, title: "내용을 불러오지 못했어요") { Task { await viewModel.load() } }
        case .loaded(let detail):
            RuleDetailHeader(rule: detail.rule, documentType: detail.documentType, isRule: detail.isRule, onShowRevisions: { isShowingRevisions = true })
            if detail.file != nil || canEdit {
                DocumentFileSection(viewModel: viewModel, file: detail.file, canUpload: canEdit)
            }
            RuleArticleChips(articles: detail.articles, isRule: detail.isRule) { number in
                withAnimation { proxy.scrollTo(number, anchor: .top) }
            }
            ForEach(detail.articles) { article in
                RuleArticleView(article: article, isRule: detail.isRule, onCompare: { onNavigate(.ruleComparison(id: detail.rule.id)) })
                    .id(article.number)
            }
        }
    }
}

#Preview {
    NavigationStack {
        RuleDetailView(viewModel: DIContainer.preview().makeRuleDetailViewModel(ruleId: "project-principles"), onNavigate: { _ in })
    }
}
