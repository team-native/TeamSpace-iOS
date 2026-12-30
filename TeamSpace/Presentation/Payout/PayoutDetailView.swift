import SwiftUI

/// 지급 요청 상세 — Founder: 지급 완료 · 보류 · 보류 풀기, FA · Admin: 취소 (웹 /inhouse/payouts/{id})
struct PayoutDetailView: View {
    @State private var viewModel: PayoutDetailViewModel
    private let onNavigate: (AppRoute) -> Void

    @Environment(\.dismiss) private var dismiss

    init(viewModel: PayoutDetailViewModel, onNavigate: @escaping (AppRoute) -> Void) {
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
        .safeAreaInset(edge: .top, spacing: 0) {
            TSNavigationBar(title: "지급 요청", onBack: { dismiss() })
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.sm)
                .background(Color.tsBackground)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .tsToast($viewModel.toastMessage)
        .sheet(item: $viewModel.sheet) { sheet in
            PayoutActionSheet(viewModel: viewModel, sheet: sheet)
                .presentationDetents([.medium, .large])
        }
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
            LoadingSkeletonView(message: "지급 요청을 불러오는 중이에요", count: 2)
        case .empty:
            EmptyStateView(icon: .searchX, title: "지급 요청을 찾을 수 없어요", message: "FA와 Founder만 볼 수 있어요.")
        case .forbidden:
            InfoBanner(message: "지급 요청은 FA와 Founder만 볼 수 있어요.", icon: .lock, style: .muted)
        case .failed(let error):
            ErrorStateView(message: error.userMessage, title: "지급 요청을 불러오지 못했어요") { Task { await viewModel.load() } }
        case .loaded(let payout):
            PayoutHeader(payout: payout)
            if payout.status == .held, !payout.holdReason.isEmpty {
                InfoBanner(message: "보류 사유 · \(payout.holdReason)", icon: .infoCircle, style: .muted)
            }
            PayoutSteps(payout: payout)
            PayoutInfoCard(payout: payout, isFounder: viewModel.isFounder, onOpenApproval: { id in
                onNavigate(.approvalDetail(documentId: id))
            }, onCopied: { viewModel.toastMessage = "계좌번호를 복사했어요." })
            if !payout.files.isEmpty {
                AttachmentSection(attachments: payout.files, downloader: viewModel.attachmentDownloader)
            }
            if !payout.paidFiles.isEmpty {
                AttachmentSection(attachments: payout.paidFiles, downloader: viewModel.attachmentDownloader)
            }
            if !viewModel.isFounder {
                InfoBanner(message: payout.requesterStatusText, icon: .infoCircle, style: .muted)
            }
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        if viewModel.canHandle {
            DualButtonBar(
                leading: ("보류", { viewModel.open(.hold) }),
                trailing: ("지급 완료로 처리", { viewModel.open(.paid) }),
                isLeadingDestructive: true,
                isDisabled: viewModel.isProcessing
            )
        } else if viewModel.canResume {
            DualButtonBar(leading: nil, trailing: ("보류 풀기", { Task { await viewModel.resume() } }), isLeadingDestructive: false, isDisabled: viewModel.isProcessing)
        } else if viewModel.canCancel {
            DualButtonBar(leading: ("지급 요청 취소", { viewModel.open(.cancel) }), trailing: nil, isLeadingDestructive: true, isDisabled: viewModel.isProcessing)
        }
    }
}

private struct PayoutHeader: View {
    let payout: PayoutRequest

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                StatusBadge(status: payout.status)
                if !payout.code.isEmpty { StatusBadge(title: payout.code, tone: .neutral) }
            }
            Text(payout.title)
                .tsFont(.title3)
                .foregroundStyle(Color.tsInk)
                .accessibilityAddTraits(.isHeader)
            Text(payout.status == .paid ? "지급한 금액" : "지급 요청 금액")
                .tsFont(.caption)
                .foregroundStyle(Color.tsInk3)
            WonText(amount: payout.shownAmount, size: 30)
        }
    }
}

/// 지급 요청 → Founder 확인 → 지급 완료 (보류 · 취소)
private struct PayoutSteps: View {
    let payout: PayoutRequest

    private var steps: [(title: String, at: Date?, done: Bool)] {
        let last: (String, Date?) = switch payout.status {
        case .held: ("보류 · Founder", payout.heldAt)
        case .canceled: ("취소", payout.canceledAt)
        default: ("지급 완료 · \(payout.paidBy.isEmpty ? "Founder" : payout.paidBy)", payout.paidAt.isEmpty ? nil : PayoutDay.date(payout.paidAt))
        }
        return [
            ("지급 요청 · \(payout.requestedBy.isEmpty ? "FA" : payout.requestedBy)", payout.requestedAt, true),
            ("Founder 확인 · \(payout.readBy.isEmpty ? "Founder" : payout.readBy)", payout.readAt, payout.readAt != nil || payout.status == .paid),
            (last.0, last.1, !payout.status.isOpen)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                HStack(spacing: Spacing.md) {
                    Image(systemName: step.done ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(step.done ? Color.tsPrimary : Color.tsInk3)
                        .accessibilityHidden(true)
                    Text(step.title)
                        .tsFont(.callout)
                        .foregroundStyle(step.done ? Color.tsInk : Color.tsInk3)
                    Spacer(minLength: Spacing.sm)
                    Text(step.at.map(TSFormat.dateTime) ?? "")
                        .tsFont(.caption2)
                        .foregroundStyle(Color.tsInk3)
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(step.done ? "완료" : "대기")
            }
        }
        .tsCard(padding: Spacing.lg)
    }
}

private struct PayoutInfoCard: View {
    let payout: PayoutRequest
    let isFounder: Bool
    let onOpenApproval: (Int) -> Void
    let onCopied: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            KeyValueRow(title: "지급 목적", value: payout.purpose.isEmpty ? "-" : payout.purpose)
            KeyValueRow(title: "지급 대상", value: payout.payee.isEmpty ? "-" : payout.payee)
            KeyValueRow(title: "은행", value: payout.bankName.isEmpty ? "-" : payout.bankName)
            KeyValueRow(title: "예금주", value: payout.accountHolder.isEmpty ? "-" : payout.accountHolder)
            KeyValueRow(title: "계좌번호") {
                HStack(spacing: Spacing.xs) {
                    KeyValueText(text: payout.accountNumber.isEmpty ? "-" : payout.accountNumber)
                    if isFounder, !payout.accountNumber.isEmpty {
                        Button("복사") {
                            UIPasteboard.general.string = payout.accountNumber
                            onCopied()
                        }
                        .tsFont(.caption2Bold)
                        .accessibilityLabel("계좌번호 복사")
                    }
                }
            }
            KeyValueRow(title: "지급 희망일", value: payout.dueDate.isEmpty ? "-" : payout.dueDate)
            KeyValueRow(title: "근거 결재") {
                // Founder 는 결재선에 없어서 결재 상세를 열 수 없어요 → 제목만 (웹 #173)
                if !isFounder, let id = Int(payout.approvalId) {
                    Button(payout.approvalTitle.isEmpty ? "결재 보기" : payout.approvalTitle) { onOpenApproval(id) }
                        .tsFont(.calloutBold)
                } else {
                    KeyValueText(text: payout.approvalTitle.isEmpty ? "-" : payout.approvalTitle)
                }
            }
            if !payout.memo.isEmpty {
                KeyValueRow(title: "전할 말", value: payout.memo)
            }
            if payout.status == .paid {
                KeyValueRow(title: "지급일", value: payout.paidAt)
                KeyValueRow(title: "처리한 사람", value: payout.paidBy.isEmpty ? "Founder" : payout.paidBy)
                if !payout.paidNote.isEmpty { KeyValueRow(title: "Founder 메모", value: payout.paidNote) }
            }
        }
        .tsCard(padding: Spacing.lg)
    }
}

/// 지급 완료 · 보류 · 취소 입력
private struct PayoutActionSheet: View {
    @Bindable var viewModel: PayoutDetailViewModel
    let sheet: PayoutDetailViewModel.Sheet

    private var title: String {
        switch sheet {
        case .paid: return "지급 완료로 처리할까요?"
        case .hold: return "지급을 보류할까요?"
        case .cancel: return "지급 요청을 취소할까요?"
        }
    }

    private var message: String {
        switch sheet {
        case .paid: return "이체한 날짜와 금액을 적어 주세요. FA에게 지급 완료 알림이 가요."
        case .hold: return "부정 지출, 회계 오류, 금융 보안 문제 등 사유를 FA에게 알려 주세요."
        case .cancel: return "Founder에게 취소 알림이 가고, 되돌릴 수 없어요."
        }
    }

    private var canSubmit: Bool {
        switch sheet {
        case .paid: return viewModel.paidAmount > 0 && !viewModel.paidFiles.isUploading
        case .hold: return !viewModel.reasonText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .cancel: return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text(title)
                    .tsFont(.title3)
                    .foregroundStyle(Color.tsInk)
                Text(message)
                    .tsFont(.caption)
                    .foregroundStyle(Color.tsInk3)
                if sheet == .paid {
                    DatePicker("지급일", selection: $viewModel.paidAt, displayedComponents: .date)
                        .tsFont(.callout)
                    ComposeField(label: "지급한 금액 (원)") {
                        TextField("0", text: $viewModel.paidAmountText)
                            .keyboardType(.numberPad)
                            .tsFont(.callout)
                    }
                    ComposeField(label: "메모 (선택)") {
                        TextField("예) 카드 결제 후 이체", text: $viewModel.paidNote)
                            .tsFont(.callout)
                    }
                    PayoutFilePicker(title: "이체 확인증 (선택)", hint: "이체 화면 캡처 · PDF", uploader: viewModel.paidFiles)
                } else {
                    ComposeField(label: sheet == .hold ? "보류 사유" : "취소 사유 (선택)") {
                        TextField(sheet == .hold ? "FA에게 전할 사유" : "취소하는 이유", text: $viewModel.reasonText)
                            .tsFont(.callout)
                    }
                }
                HStack(spacing: Spacing.sm) {
                    Button("닫기") { viewModel.sheet = nil }
                        .buttonStyle(.tsSecondary)
                    Button(sheet == .paid ? "지급 완료" : sheet == .hold ? "보류하기" : "요청 취소") {
                        Task { await viewModel.submit(sheet) }
                    }
                    .buttonStyle(.tsPrimary)
                    .disabled(!canSubmit || viewModel.isProcessing)
                }
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.tsBackground.ignoresSafeArea())
    }
}

#Preview {
    NavigationStack {
        PayoutDetailView(
            viewModel: DIContainer.preview().makePayoutDetailViewModel(payoutId: "2", user: AuthUser(id: 1, name: "Founder", roles: [.founder])),
            onNavigate: { _ in }
        )
    }
}
