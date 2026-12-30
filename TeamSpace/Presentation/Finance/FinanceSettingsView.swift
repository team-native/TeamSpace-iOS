import SwiftUI

/// 재무 요약 설정 [FA · Admin] — 운영 · 적립 풀의 지출 전 금액과 들어온 돈을 나눌 비율
struct FinanceSettingsView: View {
    @State private var viewModel: FinanceSettingsViewModel

    @Environment(\.dismiss) private var dismiss

    init(viewModel: FinanceSettingsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                content
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xxxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .top, spacing: 0) {
            TSNavigationBar(title: "재무 설정", onBack: { dismiss() })
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.sm)
                .background(Color.tsBackground)
        }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .tsToast($viewModel.toastMessage)
        .alert(viewModel.errorMessage ?? "", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            LoadingSkeletonView()
        case .empty, .forbidden:
            InfoBanner(message: "FA · 관리자만 볼 수 있는 화면이에요.", icon: .lock, style: .muted)
        case .failed(let error):
            ErrorStateView(message: error.userMessage) { Task { await viewModel.load() } }
        case .loaded:
            InfoBanner(message: "들어온 돈은 아래 비율대로 운영풀과 적립풀에 자동으로 나눠 들어가요.", style: .muted)
            if let moved = viewModel.movedDividendAmount {
                InfoBanner(message: "배당풀을 없애고 \(TSFormat.won(moved))을 운영풀로 옮겼어요. 저장하면 반영돼요.", icon: .infoCircle, style: .muted)
            }
            WorkspaceCard {
                HStack {
                    Text("나누는 비율")
                        .tsFont(.calloutBold)
                        .foregroundStyle(Color.tsInk)
                    Spacer(minLength: Spacing.sm)
                    Text(viewModel.ratioSummaryText)
                        .tsFont(.footnoteBold)
                        .foregroundStyle(Color.tsPrimary)
                        .contentTransition(.numericText())
                }
                Slider(
                    value: Binding(
                        get: { Double(viewModel.operationRatio) },
                        set: { viewModel.operationRatio = Int($0.rounded()) }
                    ),
                    in: 0...100,
                    step: 5
                )
                .tint(Color.tsPrimary)
                .accessibilityLabel("운영풀 비율")
                .accessibilityValue(viewModel.ratioSummaryText)
                HStack {
                    Text("운영 많이")
                    Spacer()
                    Text("적립 많이")
                }
                .tsFont(.caption2)
                .foregroundStyle(Color.tsInk3)
            }
            ForEach($viewModel.rows) { $row in
                WorkspaceCard {
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.pool.label)
                            .tsFont(.calloutBold)
                            .foregroundStyle(Color.tsInk)
                        Spacer(minLength: Spacing.sm)
                        Text("\(row.ratio ?? 0)%")
                            .tsFont(.footnoteBold)
                            .foregroundStyle(Color.tsInk3)
                    }
                    if let note = row.pool.note, !note.isEmpty {
                        Text(note)
                            .tsFont(.caption)
                            .foregroundStyle(Color.tsInk3)
                    }
                    ComposeField(label: "지출 전 금액 (원)") {
                        TextField("0", text: $row.amountText)
                            .keyboardType(.numberPad)
                            .tsFont(.callout)
                    }
                }
            }
            HStack {
                Spacer(minLength: Spacing.sm)
                Text(viewModel.amountTotalText)
                    .tsFont(.footnote)
                    .foregroundStyle(Color.tsInk3)
            }
            HStack(spacing: Spacing.sm) {
                Button("되돌리기") { viewModel.reset() }
                    .buttonStyle(.tsSecondary)
                    .disabled(!viewModel.hasChanges || viewModel.isSaving)
                Button("저장하기") { Task { await viewModel.save() } }
                    .buttonStyle(.tsPrimary)
                    .disabled(!viewModel.canSave)
            }
        }
    }
}

#Preview {
    NavigationStack {
        FinanceSettingsView(viewModel: DIContainer.preview().makeFinanceSettingsViewModel(user: AuthUser(id: 5, name: "이시우", roles: [.fa])))
    }
}
