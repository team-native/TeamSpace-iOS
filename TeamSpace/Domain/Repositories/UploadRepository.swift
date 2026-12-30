import Foundation

/// 첨부 파일 올리기 · 내려받기 — POST /uploads · GET /uploads/{id}
protocol UploadRepository: Sendable {
    /// 파일을 올리고 서버가 준 업로드 id 를 담은 첨부로 돌려줘요.
    func upload(fileName: String, data: Data) async throws -> FileAttachment
    /// 받은 파일을 기기 임시 폴더에 `filename` 으로 저장하고 그 주소를 돌려줘요.
    func download(id: String, filename: String) async throws -> URL
}
