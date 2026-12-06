import Foundation
import Observation

/// 08-7 프로젝트 승인 요청 — 결재(kind "프로젝트 승인")로 올리고, 최종 승인되면 서버가 전체 프로젝트에 등록해요.
@Observable
@MainActor
final class ProjectApprovalViewModel {
    static let nameLimit = 100
    static let descriptionLimit = 2_000
    static let membersPrefix = "함께할 사람: "

    var track: ProjectTrack = .native
    var name = ""
    var summary = ""
    /// 선택 — "2026.12 ~ 2027.02"
    var period = ""
    /// 선택 — "김민준(PM), 이수은(Backend)"
    var members = ""
    private(set) var isSubmitting = false
    var errorMessage: String?
    /// 고치는 중인 결재 (작성 중 · 반려). nil 이면 새로 올려요.
    private(set) var documentId: Int?

    private let submitDocumentUseCase: SubmitDocumentUseCase

    init(submitDocumentUseCase: SubmitDocumentUseCase) {
        self.submitDocumentUseCase = submitDocumentUseCase
    }

    var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSubmitting
    }

    /// 작성 중 · 반려된 결재를 고칠 때 — 사유에서 소개와 "함께할 사람"을 나눠 읽어요 (웹과 같은 형식).
    func prefill(from detail: ApprovalDetail) {
        documentId = detail.item.id
        name = detail.item.title
        if let value = detail.fieldValue("구분").flatMap(ProjectTrack.init(serverValue:)) { track = value }
        period = detail.fieldValue("기간") ?? ""
        let parts = detail.reason.components(separatedBy: "\n\n" + Self.membersPrefix)
        summary = parts.first ?? ""
        members = parts.count > 1 ? parts[1] : (detail.fieldValue("함께할 사람") ?? "")
    }

    var draft: DocumentDraft {
        let trimmedMembers = members.trimmingCharacters(in: .whitespaces)
        let trimmedPeriod = period.trimmingCharacters(in: .whitespaces)
        var fields = [ApprovalField(title: "구분", value: track.serverValue)]
        if !trimmedPeriod.isEmpty { fields.append(ApprovalField(title: "기간", value: trimmedPeriod)) }
        if !trimmedMembers.isEmpty { fields.append(ApprovalField(title: "함께할 사람", value: trimmedMembers)) }
        let reason = [summary.trimmingCharacters(in: .whitespacesAndNewlines), trimmedMembers.isEmpty ? "" : Self.membersPrefix + trimmedMembers]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
        return DocumentDraft(
            kind: .projectApproval,
            title: String(name.trimmingCharacters(in: .whitespaces).prefix(Self.nameLimit)),
            amount: nil,
            fields: fields,
            reason: reason,
            attachmentNames: []
        )
    }

    func submit() async -> SubmittedDocument? {
        await run { try await self.submitDocumentUseCase.submit(self.draft, documentId: self.documentId) }
    }

    func saveDraft() async -> Bool {
        await run { try await self.submitDocumentUseCase.saveDraft(self.draft, documentId: self.documentId) } != nil
    }

    private func run(_ work: () async throws -> Int) async -> SubmittedDocument? {
        guard !isSubmitting else { return nil }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            let id = try await work()
            return SubmittedDocument(documentId: id, firstApproverName: ApprovalLinePreview.defaultLine.first?.name ?? "")
        } catch {
            AppLog.record(error, context: "approval.project")
            errorMessage = error.userMessage
            return nil
        }
    }
}

/// 프로젝트 구분 — 서버는 Native · NativeLab 만 받아요.
enum ProjectTrack: String, CaseIterable, Hashable, Sendable {
    case native
    case nativeLab

    var serverValue: String { self == .native ? "Native" : "NativeLab" }
    var title: String { self == .native ? "Native 프로젝트" : "NativeLab 외주" }

    init?(serverValue: String) {
        guard let track = Self.allCases.first(where: { $0.serverValue == serverValue }) else { return nil }
        self = track
    }
}
