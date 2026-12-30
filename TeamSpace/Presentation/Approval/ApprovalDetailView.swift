import SwiftUI

/// 05-3 내 결재 상세 · 05-4 받은 결재 상세 (검토)
struct ApprovalDetailView: View {
    @State private var viewModel: ApprovalDetailViewModel
    private let onNavigate: (AppRoute) -> Void
    /// 승인된 비용 결재의 Founder 지급 요청 양식
    private let makePayoutCompose: ((ApprovalDetail) -> PayoutComposeViewModel)?

    @Environment(\.dismiss) private var dismiss

    init(
        viewModel: ApprovalDetailViewModel,
        onNavigate: @escaping (AppRoute) -> Void,
        makePayoutCompose: ((ApprovalDetail) -> PayoutComposeViewModel)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onNavigate = onNavigate
        self.makePayoutCompose = makePayoutCompose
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
            TSNavigationBar(title: viewModel.detail?.isMine == false ? "결재 검토" : "결재 상세", onBack: { dismiss() })
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.sm)
                .background(Color.tsBackground)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .overlay { dialogOverlay }
        .animation(.easeInOut(duration: 0.2), value: viewModel.dialog)
        .task { await viewModel.load() }
        .onChange(of: viewModel.didWithdraw) { _, didWithdraw in
            if didWithdraw { dismiss() }
        }
        .modifier(ApprovalDetailAlerts(viewModel: viewModel))
        .confirmationDialog("Founder에게 지급 요청을 보낼까요?", isPresented: $viewModel.isPayoutPromptPresented, titleVisibility: .visible) {
            Button("양식 작성") { viewModel.isPayoutComposePresented = true }
            Button("나중에", role: .cancel) {}
        } message: {
            Text("승인한 비용을 Founder가 지급할 수 있도록 지급 요청 양식을 작성해요. 나중에 이 화면에서 보내도 돼요.")
        }
        .sheet(isPresented: $viewModel.isPayoutComposePresented) {
            if let detail = viewModel.detail, let makePayoutCompose {
                PayoutComposeView(viewModel: makePayoutCompose(detail)) { viewModel.payoutSent($0) }
                    .presentationDragIndicator(.visible)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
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
            if viewModel.isPayoutTarget, makePayoutCompose != nil {
                ApprovalPayoutCard(
                    state: viewModel.payoutState,
                    onSend: { viewModel.isPayoutComposePresented = true },
                    onOpen: { onNavigate(.payoutDetail(id: $0)) }
                )
            }
            if detail.isMine {
                MyApprovalDetailContent(detail: detail, downloader: viewModel.attachmentDownloader)
            } else {
                ReviewApprovalContent(detail: detail, meta: viewModel.reviewMeta, viewModel: viewModel)
            }
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        if let detail = viewModel.detail {
            if detail.canDecide {
                DualButtonBar(
                    leading: ("반려", { viewModel.isRejectAlertPresented = true }),
                    trailing: ("승인하기", { viewModel.dialog = .approveConfirm }),
                    isLeadingDestructive: true,
                    isDisabled: viewModel.isProcessing
                )
            } else if detail.canEdit || detail.canWithdraw {
                // 서버 규칙: 검토 중이면 취소만, 반려면 고쳐서 다시 올리기만, 작성 중이면 둘 다
                DualButtonBar(
                    leading: detail.canWithdraw ? ("요청 취소", { viewModel.isWithdrawConfirmPresented = true }) : nil,
                    trailing: detail.canEdit
                        ? (detail.item.status == .rejected ? "수정 후 다시 올리기" : "수정하기", { onNavigate(.approvalEdit(documentId: detail.item.id)) })
                        : nil,
                    isLeadingDestructive: false,
                    isDisabled: viewModel.isProcessing
                )
            }
        }
    }

    @ViewBuilder
    private var dialogOverlay: some View {
        if let dialog = viewModel.dialog, let detail = viewModel.detail {
            switch dialog {
            case .approveConfirm:
                ApproveConfirmDialog(
                    nextApprover: detail.nextApprover,
                    isProcessing: viewModel.isProcessing,
                    onApprove: { Task { await viewModel.approve() } },
                    onCancel: { viewModel.dialog = nil }
                )
            case .completed(let decision):
                DecisionCompletedDialog(decision: decision, requesterName: detail.item.requesterName) {
                    // 비용 결재를 최종 승인했으면 화면에 남아서 지급 요청을 물어요.
                    if !viewModel.finishDecisionDialog() { dismiss() }
                }
            }
        }
    }
}

/// 승인된 비용 결재의 Founder 지급 요청 카드 (웹 결재 상세 aside)
private struct ApprovalPayoutCard: View {
    let state: ApprovalPayoutState
    let onSend: () -> Void
    let onOpen: (String) -> Void

    var body: some View {
        switch state {
        case .unknown, .unavailable:
            EmptyView()
        case .notSent, .sent:
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text("Founder 지급 요청")
                        .tsFont(.bodyBold)
                        .foregroundStyle(Color.tsInk)
                    Spacer(minLength: Spacing.sm)
                    if case .sent(let payout) = state {
                        StatusBadge(status: payout.status, size: .small)
                    } else {
                        StatusBadge(title: "보내기 전", tone: .warning, size: .small)
                    }
                }
                if case .sent(let payout) = state {
                    Text(payout.requesterStatusText)
                        .tsFont(.caption)
                        .foregroundStyle(Color.tsInk3)
                    Button("지급 요청 보기") { onOpen(payout.id) }
                        .buttonStyle(.tsSecondary)
                } else {
                    Text("승인된 비용이에요. Founder에게 지급을 요청해야 돈이 나가요.")
                        .tsFont(.caption)
                        .foregroundStyle(Color.tsInk3)
                    Button("지급 요청 보내기", action: onSend)
                        .buttonStyle(.tsPrimary)
                }
            }
            .tsCard(padding: Spacing.lg)
        }
    }
}

/// 05-8 반려 사유 · 요청 취소 확인 · 토스트
private struct ApprovalDetailAlerts: ViewModifier {
    @Bindable var viewModel: ApprovalDetailViewModel

    func body(content: Content) -> some View {
        content
            .alert("반려 사유", isPresented: $viewModel.isRejectAlertPresented) {
                TextField("예) 예산 초과, 정보 부족", text: $viewModel.rejectReason)
                Button("취소", role: .cancel) { viewModel.rejectReason = "" }
                Button("반려") { Task { await viewModel.reject() } }
            } message: {
                Text("요청자에게 사유가 그대로 전달돼요.")
            }
            .confirmationDialog("결재 요청을 취소할까요?", isPresented: $viewModel.isWithdrawConfirmPresented, titleVisibility: .visible) {
                Button("요청 취소", role: .destructive) { Task { await viewModel.withdraw() } }
                Button("닫기", role: .cancel) {}
            } message: {
                Text("취소하면 작성 중 상태로 돌아가요.")
            }
            .alert(viewModel.toastMessage ?? "", isPresented: toastBinding) {
                Button("확인", role: .cancel) {}
            }
    }

    private var toastBinding: Binding<Bool> {
        Binding(
            get: { viewModel.toastMessage != nil },
            set: { if !$0 { viewModel.toastMessage = nil } }
        )
    }
}

#Preview("05-3 내 결재") {
    NavigationStack {
        ApprovalDetailView(viewModel: DIContainer.preview().makeApprovalDetailViewModel(documentId: 1), onNavigate: { _ in })
    }
}

#Preview("05-4 받은 결재") {
    NavigationStack {
        ApprovalDetailView(viewModel: DIContainer.preview().makeApprovalDetailViewModel(documentId: 11), onNavigate: { _ in })
    }
}
