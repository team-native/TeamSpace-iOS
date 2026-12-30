import SwiftUI
import UniformTypeIdentifiers

/// 문서 상세의 원본 파일 — 누르면 앱 안에서 미리보기(엑셀 · PDF 등)로 열고, 관리자는 올리거나 바꿀 수 있어요.
struct DocumentFileSection: View {
    let viewModel: RuleDetailViewModel
    let file: FileAttachment?
    let canUpload: Bool

    @State private var isImporting = false
    @State private var pickedURL: URL?

    /// 엑셀 · CSV · 워드 · PDF · 이미지
    static let contentTypes: [UTType] = [.pdf, .image, .commaSeparatedText, .spreadsheet]
        + ["xlsx", "xls", "docx", "doc"].compactMap { UTType(filenameExtension: $0) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if let file {
                AttachmentSection(title: "원본 파일", attachments: [file], downloader: viewModel.attachmentDownloader)
            }
            if canUpload {
                Button { isImporting = true } label: {
                    HStack(spacing: Spacing.xs) {
                        if viewModel.isUploadingFile {
                            ProgressView().controlSize(.small)
                        } else {
                            TSIcon.plus.sized(.base, weight: .semibold)
                        }
                        Text(title).tsFont(.footnoteBold)
                    }
                    .foregroundStyle(Color.tsPrimary)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                            .strokeBorder(Color.tsPrimary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4]))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isUploadingFile)
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: Self.contentTypes) { result in
            if case .success(let url) = result { pickedURL = url }
        }
        .alert(file == nil ? "이 파일을 올릴까요?" : "이 파일로 바꿀까요?", isPresented: Binding(
            get: { pickedURL != nil },
            set: { if !$0 { pickedURL = nil } }
        ), presenting: pickedURL) { url in
            Button("올리기") { Task { await viewModel.attachFile(url: url) } }
            Button("취소", role: .cancel) {}
        } message: { url in
            Text("\(url.lastPathComponent)\n이 문서를 볼 수 있는 구성원은 모두 받을 수 있어요.")
        }
    }

    private var title: String {
        if viewModel.isUploadingFile { return "올리는 중…" }
        return file == nil ? "엑셀 · PDF 파일 올리기" : "파일 바꾸기"
    }
}
