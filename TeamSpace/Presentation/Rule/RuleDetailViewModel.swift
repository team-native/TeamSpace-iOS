import Foundation
import Observation

/// 09-2 규칙 상세 · 09-4 개정 비교 — 조항별 본문 · 읽음 확인
@Observable
@MainActor
final class RuleDetailViewModel {
    private(set) var state: ViewState<RuleDetail> = .idle
    private(set) var isAcknowledging = false
    private(set) var isUploadingFile = false
    let attachmentDownloader: AttachmentDownloadViewModel?
    var errorMessage: String?

    private let ruleId: String
    private let fetchRuleDetailUseCase: FetchRuleDetailUseCase
    private let acknowledgeRuleUseCase: AcknowledgeRuleUseCase

    private let attachDocumentFileUseCase: AttachDocumentFileUseCase?

    init(
        ruleId: String,
        fetchRuleDetailUseCase: FetchRuleDetailUseCase,
        acknowledgeRuleUseCase: AcknowledgeRuleUseCase,
        attachDocumentFileUseCase: AttachDocumentFileUseCase? = nil,
        attachmentDownloader: AttachmentDownloadViewModel? = nil
    ) {
        self.attachDocumentFileUseCase = attachDocumentFileUseCase
        self.attachmentDownloader = attachmentDownloader
        self.ruleId = ruleId
        self.fetchRuleDetailUseCase = fetchRuleDetailUseCase
        self.acknowledgeRuleUseCase = acknowledgeRuleUseCase
    }

    var detail: RuleDetail? { state.value }

    /// 아래 줄 왼쪽 — "읽어보는 중..." / "10.16 읽음 확인 완료"
    var readingText: String {
        guard let acknowledgedAt = detail?.acknowledgedAt else { return "읽어보는 중..." }
        return "\(TSFormat.shortDate(acknowledgedAt)) 읽음 확인 완료"
    }

    var isAcknowledged: Bool { detail?.acknowledgedAt != nil }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await fetchRuleDetailUseCase.execute(id: ruleId))
        } catch AppError.forbidden {
            state = .forbidden
        } catch {
            AppLog.record(error, context: "rule.detail.load")
            if state.value == nil { state = .failed(error) }
        }
    }

    /// 파일 앱에서 고른 파일을 올려 문서에 붙이고 다시 불러와요.
    func attachFile(url: URL) async {
        let isScoped = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if isScoped { url.stopAccessingSecurityScopedResource() }
        guard let data else {
            errorMessage = "파일을 읽지 못했어요."
            return
        }
        await attachFile(name: url.lastPathComponent, data: data)
    }

    func attachFile(name: String, data: Data) async {
        guard let attachDocumentFileUseCase, !isUploadingFile else { return }
        isUploadingFile = true
        defer { isUploadingFile = false }
        do {
            try await attachDocumentFileUseCase.execute(documentId: ruleId, fileName: name, data: data)
            await load()
        } catch {
            AppLog.record(error, context: "document.file.attach")
            errorMessage = error.userMessage
        }
    }

    func acknowledge() async {
        guard let detail = detail, !isAcknowledging else { return }
        isAcknowledging = true
        defer { isAcknowledging = false }
        do {
            state = .loaded(try await acknowledgeRuleUseCase.execute(detail))
        } catch {
            AppLog.record(error, context: "rule.acknowledge")
            errorMessage = error.userMessage
        }
    }
}
