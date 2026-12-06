import SwiftUI

/// 08-7 프로젝트 승인 요청 (시트)
struct ProjectApprovalSheet: View {
    @State private var viewModel: ProjectApprovalViewModel
    private let onFinish: (SubmittedDocument?) -> Void

    init(viewModel: ProjectApprovalViewModel, onFinish: @escaping (SubmittedDocument?) -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onFinish = onFinish
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ComposeSheetHeader(
                    title: "프로젝트 승인 요청",
                    subtitle: "결재로 올라가고, 최종 승인되면 전체 프로젝트에 자동으로 올라가요.",
                    onClose: { onFinish(nil) }
                )
                ProjectApprovalFields(viewModel: viewModel)
                ApprovalLinePreview(approvers: ApprovalLinePreview.defaultLine)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.top, Spacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .background(Color.tsSurface)
        .alert(viewModel.errorMessage ?? "", isPresented: errorBinding) {
            Button("확인", role: .cancel) {}
        }
    }

    private var actions: some View {
        HStack(spacing: Spacing.sm) {
            Button {
                Task { if await viewModel.saveDraft() { onFinish(nil) } }
            } label: {
                Text("임시 저장")
                    .tsFont(.bodyBold)
                    .foregroundStyle(Color.tsInk2)
                    .frame(width: 95, height: 50)
                    .background(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous).fill(Color.tsSurface2))
            }
            .buttonStyle(.plain)
            Button("승인 요청 올리기") {
                Task { if let result = await viewModel.submit() { onFinish(result) } }
            }
            .buttonStyle(.tsPrimary)
            .disabled(!viewModel.canSubmit)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.md)
        .background(Color.tsSurface)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
}

/// 구분 · 이름 · 소개 · 기간(선택) · 함께할 사람(선택)
private struct ProjectApprovalFields: View {
    @Bindable var viewModel: ProjectApprovalViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("구분")
                .tsFont(.captionBold)
                .foregroundStyle(Color.tsInk2)
            HStack(spacing: Spacing.xs) {
                ForEach(ProjectTrack.allCases, id: \.self) { track in
                    let isSelected = viewModel.track == track
                    Button { viewModel.track = track } label: {
                        Text(track.title)
                            .tsFont(isSelected ? .footnoteBold : .footnoteMedium)
                            .foregroundStyle(isSelected ? Color.tsOnPrimary : Color.tsInk2)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Capsule().fill(isSelected ? Color.tsPrimary : Color.tsSurface2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        ComposeField(label: "프로젝트 이름") {
            TextField("예) Book-on V2", text: $viewModel.name)
                .tsFont(.callout)
        }
        ComposeField(label: "소개", height: 96) {
            TextField("무엇을 왜 만드는지, 목표와 범위를 적어주세요", text: $viewModel.summary, axis: .vertical)
                .lineLimit(3...8)
                .tsFont(.callout)
                .padding(.vertical, Spacing.md)
        }
        ComposeField(label: "기간 (선택)") {
            TextField("예) 2026.12 ~ 2027.02", text: $viewModel.period)
                .tsFont(.callout)
        }
        ComposeField(label: "함께할 사람 (선택)") {
            TextField("예) 김민준(PM), 이수은(Backend)", text: $viewModel.members)
                .tsFont(.callout)
        }
    }
}
