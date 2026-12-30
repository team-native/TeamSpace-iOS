import SwiftUI
import UniformTypeIdentifiers

/// 지급 요청 증빙 고르기 — 올린 파일 목록과 "파일 추가"
struct PayoutFilePicker: View {
    let title: String
    let hint: String
    @Bindable var uploader: PayoutFileUploader
    @State private var isImporting = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .tsFont(.captionBold)
                .foregroundStyle(Color.tsInk2)
            ForEach(uploader.files) { file in
                HStack(spacing: Spacing.sm) {
                    TSIcon.file.sized(.base).foregroundStyle(Color.tsPrimary)
                    VStack(alignment: .leading, spacing: Spacing.xxxs) {
                        Text(file.name).tsFont(.footnote).foregroundStyle(Color.tsInk).lineLimit(1)
                        Text(file.sizeText).tsFont(.caption2).foregroundStyle(Color.tsInk3)
                    }
                    Spacer(minLength: Spacing.sm)
                    Button { uploader.remove(file) } label: { TSIcon.close.sized(.sm, weight: .bold) }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.tsInk3)
                        .accessibilityLabel("\(file.name) 삭제")
                }
            }
            Button { isImporting = true } label: {
                VStack(spacing: Spacing.xxxs) {
                    HStack(spacing: Spacing.xs) {
                        if uploader.isUploading {
                            ProgressView().controlSize(.small)
                        } else {
                            TSIcon.plus.sized(.base, weight: .semibold)
                        }
                        Text(uploader.isUploading ? "\(uploader.uploadingCount)개 올리는 중…" : "파일 추가").tsFont(.calloutBold)
                    }
                    Text(hint).tsFont(.caption2).foregroundStyle(Color.tsInk3)
                }
                .foregroundStyle(Color.tsPrimary)
                .frame(maxWidth: .infinity, minHeight: 56)
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                        .strokeBorder(Color.tsPrimary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4]))
                }
            }
            .buttonStyle(.plain)
            .disabled(uploader.isUploading)
            if let error = uploader.errorMessage {
                Text(error).tsFont(.caption).foregroundStyle(Color.tsNegative)
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            uploader.errorMessage = nil
            Task { await uploader.add(urls: urls) }
        }
    }
}
