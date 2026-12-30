import SwiftUI

/// 지급 요청함 [FA · Admin · Founder] (웹 /inhouse/payouts)
struct PayoutListView: View {
    @State private var viewModel: PayoutListViewModel
    private let onNavigate: (AppRoute) -> Void

    @Environment(\.dismiss) private var dismiss

    init(viewModel: PayoutListViewModel, onNavigate: @escaping (AppRoute) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onNavigate = onNavigate
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                content
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xxxl)
        }
        .refreshable { await viewModel.load() }
        .safeAreaInset(edge: .top, spacing: 0) {
            TSNavigationBar(title: "지급 요청", onBack: { dismiss() })
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.sm)
                .background(Color.tsBackground)
        }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            LoadingSkeletonView(message: "지급 요청을 불러오는 중이에요", count: 3)
        case .empty, .forbidden:
            InfoBanner(message: "지급 요청은 FA와 Founder만 볼 수 있어요.", icon: .lock, style: .muted)
        case .failed(let error):
            ErrorStateView(message: error.userMessage, title: "지급 요청을 불러오지 못했어요") { Task { await viewModel.load() } }
        case .loaded:
            Text(viewModel.headline)
                .tsFont(.caption)
                .foregroundStyle(Color.tsInk3)
            HStack(spacing: Spacing.sm) {
                PayoutStat(title: viewModel.isFounder ? "처리할 요청" : "지급 대기", value: "\(viewModel.openCount)건")
                PayoutStat(title: "지급 대기 금액", value: TSFormat.won(viewModel.openAmount))
                PayoutStat(title: "이번 달 지급", value: "\(viewModel.paidThisMonthCount)건")
            }
            FilterChipBar(
                items: [nil] + PayoutStatus.allCases.map(Optional.some),
                selection: viewModel.filter,
                title: { $0?.rawValue ?? "전체" },
                count: { viewModel.count($0) },
                onSelect: { viewModel.filter = $0 }
            )
            if viewModel.shown.isEmpty {
                EmptyStateView(
                    icon: .checkCircle,
                    title: viewModel.filter.map { "\($0.rawValue) 요청이 없어요" } ?? "아직 지급 요청이 없어요",
                    message: viewModel.isFounder ? "FA가 지급 요청을 보내면 알림으로 알려드려요." : "비용 결재를 최종 승인하면 지급 요청을 보낼 수 있어요."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(viewModel.shown) { payout in
                        Button { onNavigate(.payoutDetail(id: payout.id)) } label: {
                            PayoutRow(payout: payout)
                        }
                        .buttonStyle(.plain)
                        if payout.id != viewModel.shown.last?.id { TSDivider() }
                    }
                }
                .tsCard(padding: Spacing.lg)
            }
        }
    }
}

private struct PayoutStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(title)
                .tsFont(.caption2)
                .foregroundStyle(Color.tsInk3)
            Text(value)
                .tsFont(.footnoteBold)
                .foregroundStyle(Color.tsInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsCard(padding: Spacing.md)
        .accessibilityElement(children: .combine)
    }
}

/// 목록 한 줄 — 상태 · 건명 · 보조 문구 · 금액
struct PayoutRow: View {
    let payout: PayoutRequest

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                StatusBadge(status: payout.status, size: .small)
                Text(payout.title)
                    .tsFont(.calloutBold)
                    .foregroundStyle(Color.tsInk)
                    .multilineTextAlignment(.leading)
                Text(payout.listMeta)
                    .tsFont(.caption2)
                    .foregroundStyle(Color.tsInk3)
            }
            Spacer(minLength: Spacing.sm)
            VStack(alignment: .trailing, spacing: Spacing.xxs) {
                Text(TSFormat.won(payout.shownAmount))
                    .tsFont(.footnoteBold)
                    .foregroundStyle(Color.tsInk)
                Text(payout.listDateText)
                    .tsFont(.caption2)
                    .foregroundStyle(Color.tsInk3)
            }
        }
        .padding(.vertical, Spacing.md)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        PayoutListView(viewModel: DIContainer.preview().makePayoutListViewModel(user: AuthUser(id: 1, name: "FA", roles: [.fa])), onNavigate: { _ in })
    }
}
