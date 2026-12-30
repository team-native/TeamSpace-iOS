import Foundation

final class RuleRepositoryImpl: RuleRepository, @unchecked Sendable {
    private let loader: DocPageLoader
    private let acknowledgements: RuleAcknowledgementStore

    init(client: APIClient, acknowledgements: RuleAcknowledgementStore = RuleAcknowledgementStore()) {
        self.loader = DocPageLoader(client: client)
        self.acknowledgements = acknowledgements
    }

    /// 서버 규정(`/rules`) + 문서함의 운영 규칙 · 재무 문서. 규정을 못 받으면 문서만 보여줘요.
    func fetchRules() async throws -> [RuleSummary] {
        async let rulesRequest = try? loader.fetchServerRules()
        let docs = try await loader.fetchDocs()
            .filter(\.isRule)
            .map { $0.toRuleSummary(isAcknowledged: acknowledgements.acknowledgedAt($0.slug) != nil) }
        let rules = (await rulesRequest ?? [])
            .map { $0.toRuleSummary(isAcknowledged: acknowledgements.acknowledgedAt($0.slug) != nil) }
        return rules + docs
    }

    /// 개정 이력은 없어도 본문은 보여줘요.
    func fetchRuleDetail(id: String) async throws -> RuleDetail {
        if RuleSummary.isServerRule(id: id) {
            return try await loader.fetchServerRule(slug: id).toDetail(acknowledgedAt: acknowledgements.acknowledgedAt(id))
        }
        async let docRequest = loader.request(Endpoint(method: .get, path: DocPageLoader.path(id)), as: ServerDocDTO.self)
        async let historyRequest = loader.request(
            Endpoint(method: .get, path: DocPageLoader.path(id, "history")),
            as: CursorPageDTO<ServerDocHistoryDTO>.self
        )
        let doc = try await docRequest
        let revisions = ((try? await historyRequest)?.items ?? []).compactMap { $0.toEntity() }
        let acknowledgedAt = acknowledgements.acknowledgedAt(id)
        return RuleDetail(
            rule: doc.toRuleSummary(isAcknowledged: acknowledgedAt != nil, revisionCount: revisions.count),
            articles: doc.articles(),
            acknowledgedAt: acknowledgedAt,
            revisions: revisions,
            summaryText: doc.copy ?? "",
            categoryText: doc.category ?? "",
            documentType: doc.libraryCategory,
            file: doc.originalFile
        )
    }

    func saveRule(_ draft: RuleDraft, slug: String) async throws -> String {
        let body = ServerDocWriteRequestDTO(draft, slug: slug)
        return try await loader.request(Endpoint(method: .post, path: "admin/docs", body: body), as: ServerDocSavedDTO.self).slug
    }

    func attachFile(_ file: FileAttachment, size: Int, to slug: String) async throws {
        guard let fileId = file.fileId else { throw AppError.invalidInput("올린 파일을 찾지 못했어요.") }
        // 서버는 시행일을 보내지 않으면 지워서, 지금 문서의 값을 그대로 다시 보내요.
        let doc = try await loader.request(Endpoint(method: .get, path: DocPageLoader.path(slug)), as: ServerDocDTO.self)
        let body = ServerDocFileRequestDTO(
            slug: slug, title: doc.title, effective: doc.effective, fileId: fileId, fileName: file.name, fileSize: size,
            note: doc.originalFile == nil ? "원본 파일 추가" : "원본 파일 변경", notify: false
        )
        _ = try await loader.request(Endpoint(method: .post, path: "admin/docs", body: body), as: ServerDocSavedDTO.self)
    }

    /// 서버 규정은 읽음 API 가 없어 이 기기에만 기억해요.
    func acknowledge(ruleId: String) async throws -> Date {
        if RuleSummary.isServerRule(id: ruleId) {
            let date = acknowledgements.acknowledgedAt(ruleId) ?? Date()
            acknowledgements.save(date, for: ruleId)
            return date
        }
        _ = try await loader.request(Endpoint(method: .post, path: DocPageLoader.path(ruleId, "read")), as: ServerDocReadDTO.self)
        let date = acknowledgements.acknowledgedAt(ruleId) ?? Date()
        acknowledgements.save(date, for: ruleId)
        return date
    }
}
