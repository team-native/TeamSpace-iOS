import SwiftUI

/// Founder 지급 요청 양식 (웹 `PayoutRequestModal`) — 결재 상세에서 시트로 열어요.
struct PayoutComposeView: View {
    @State private var viewModel: PayoutComposeViewModel
    private let onSent: (PayoutRequest) -> Void

    @Environment(\.dismiss) private var dismiss

    init(viewModel: PayoutComposeViewModel, onSent: @escaping (PayoutRequest) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onSent = onSent
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text("Founder 지급 요청")
                    .tsFont(.title3)
                    .foregroundStyle(Color.tsInk)
                    .accessibilityAddTraits(.isHeader)
                Text("재정권한 분리제에 따라 자금 지급은 Founder가 해요. 보내면 Founder에게 알림이 가요.")
                    .tsFont(.caption)
                    .foregroundStyle(Color.tsInk3)
                InfoBanner(
                    message: "승인된 결재 · \(viewModel.approval.item.title)\n\(viewModel.approval.item.requesterName) · 승인 금액 \(viewModel.approval.item.amount.map(TSFormat.won) ?? "-")",
                    icon: .wallet,
                    style: .muted
                )
                fields
                if !viewModel.attachments.isEmpty {
                    Text("결재에 붙은 증빙 \(viewModel.attachments.count)개를 함께 보내요.")
                        .tsFont(.caption)
                        .foregroundStyle(Color.tsInk3)
                }
                HStack(spacing: Spacing.sm) {
                    Button("나중에") { dismiss() }
                        .buttonStyle(.tsSecondary)
                    Button(viewModel.isSending ? "보내는 중…" : "지급 요청 보내기") { Task { await viewModel.send() } }
                        .buttonStyle(.tsPrimary)
                        .disabled(!viewModel.canSend)
                }
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.tsBackground.ignoresSafeArea())
        .onChange(of: viewModel.sent) { _, sent in
            if let sent { onSent(sent) }
        }
        .alert(viewModel.errorMessage ?? "", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("확인", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var fields: some View {
        ComposeField(label: "지급 건명") {
            TextField("지급 건명", text: $viewModel.title).tsFont(.callout)
        }
        ComposeField(label: "지급 금액 (원)") {
            TextField("0", text: $viewModel.amountText).keyboardType(.numberPad).tsFont(.callout)
        }
        DatePicker("지급 희망일", selection: $viewModel.dueDate, displayedComponents: .date)
            .tsFont(.callout)
        ComposeField(label: "지급 목적") {
            TextField("어디에 쓰는 돈인지 적어주세요", text: $viewModel.purpose, axis: .vertical).tsFont(.callout)
        }
        ComposeField(label: "지급 대상") {
            TextField("받는 사람 또는 업체", text: $viewModel.payee).tsFont(.callout)
        }
        ComposeField(label: "예금주") {
            TextField("예금주", text: $viewModel.accountHolder).tsFont(.callout)
        }
        ComposeField(label: "은행") {
            TextField("예: 카카오뱅크", text: $viewModel.bankName).tsFont(.callout)
        }
        ComposeField(label: "계좌번호") {
            TextField("- 없이 입력", text: $viewModel.accountNumber).keyboardType(.numberPad).tsFont(.callout)
        }
        ComposeField(label: "Founder에게 전할 말 (선택)") {
            TextField("급하게 필요한 이유, 나눠서 보내야 하는 경우 등", text: $viewModel.memo, axis: .vertical).tsFont(.callout)
        }
    }
}
