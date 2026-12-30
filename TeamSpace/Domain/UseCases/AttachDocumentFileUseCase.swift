import Foundation

/// 문서 원본 파일(엑셀 · PDF 등) 올리기 [Admin] — /uploads 에 올린 뒤 문서에 붙여요.
struct AttachDocumentFileUseCase: Sendable {
    private let uploadFileUseCase: UploadFileUseCase
    private let ruleRepository: RuleRepository

    init(uploadFileUseCase: UploadFileUseCase, ruleRepository: RuleRepository) {
        self.uploadFileUseCase = uploadFileUseCase
        self.ruleRepository = ruleRepository
    }

    func execute(documentId: String, fileName: String, data: Data) async throws {
        let file = try await uploadFileUseCase.execute(fileName: fileName, data: data)
        try await ruleRepository.attachFile(file, size: data.count, to: documentId)
    }
}
