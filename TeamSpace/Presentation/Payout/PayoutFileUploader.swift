import Foundation
import Observation

/// 지급 요청 증빙 · 이체 확인증 — 고르면 바로 /uploads 에 올리고 받은 id 를 모아요. (웹 `FilePicker`)
@Observable
@MainActor
final class PayoutFileUploader {
    private(set) var files: [FileAttachment]
    /// 올리는 중인 파일 수
    private(set) var uploadingCount = 0
    var errorMessage: String?

    private let uploadFileUseCase: UploadFileUseCase?

    init(files: [FileAttachment] = [], uploadFileUseCase: UploadFileUseCase?) {
        self.files = files
        self.uploadFileUseCase = uploadFileUseCase
    }

    var isUploading: Bool { uploadingCount > 0 }
    var fileIds: [String] { files.compactMap(\.fileId) }

    func add(fileName: String, data: Data) async {
        guard let uploadFileUseCase else { return }
        uploadingCount += 1
        defer { uploadingCount -= 1 }
        do {
            let uploaded = try await uploadFileUseCase.execute(fileName: fileName, data: data)
            if !files.contains(where: { $0.fileId == uploaded.fileId }) { files.append(uploaded) }
        } catch {
            AppLog.record(error, context: "payout.upload")
            errorMessage = "\(fileName): \(error.userMessage)"
        }
    }

    /// 파일 앱에서 고른 파일들 — 보안 범위를 열고 읽어서 하나씩 올려요.
    func add(urls: [URL]) async {
        for url in urls {
            let isScoped = url.startAccessingSecurityScopedResource()
            let data = try? Data(contentsOf: url)
            if isScoped { url.stopAccessingSecurityScopedResource() }
            guard let data else {
                errorMessage = "\(url.lastPathComponent): 파일을 읽지 못했어요."
                continue
            }
            await add(fileName: url.lastPathComponent, data: data)
        }
    }

    func remove(_ file: FileAttachment) {
        files.removeAll { $0.id == file.id }
    }
}
