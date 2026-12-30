import Foundation

/// 증빙 파일 올리기 — 서버 한도(10MB)를 넘으면 올리지 않아요.
struct UploadFileUseCase: Sendable {
    static let maxBytes = 10 * 1024 * 1024
    private let uploadRepository: UploadRepository

    init(uploadRepository: UploadRepository) {
        self.uploadRepository = uploadRepository
    }

    func execute(fileName: String, data: Data) async throws -> FileAttachment {
        guard !data.isEmpty else { throw AppError.invalidInput("빈 파일은 올릴 수 없어요.") }
        guard data.count <= Self.maxBytes else { throw AppError.invalidInput("10MB 이하 파일만 올릴 수 있어요.") }
        return try await uploadRepository.upload(fileName: fileName, data: data)
    }
}
