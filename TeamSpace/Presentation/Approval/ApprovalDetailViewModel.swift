import Foundation
import Observation

/// 05-9 · 05-10 커스텀 알림창
enum ApprovalDialog: Equatable {
    /// 05-9 승인 확인
    case approveConfirm
    /// 05-10 처리 완료
    case completed(ApprovalDecision)
}

/// 승인된 비용 결재에 걸린 Founder 지급 요청
enum ApprovalPayoutState: Equatable {
    /// 아직 확인 전 (카드를 그리지 않아요)
    case unknown
    /// 서버에 지급 요청 기능이 없거나 볼 권한이 없어요.
    case unavailable
    case notSent
    case sent(PayoutRequest)
}

/// 05-3 내 결재 상세 · 05-4 받은 결재 상세 (검토)
@Observable
@MainActor
final class ApprovalDetailViewModel {
    private(set) var state: ViewState<ApprovalDetail> = .idle
    private(set) var isProcessing = false
    var commentDraft = ""
    var rejectReason = ""
    var dialog: ApprovalDialog?
    var isRejectAlertPresented = false
    var isWithdrawConfirmPresented = false
    var toastMessage: String?
    /// 요청 취소가 끝나면 이전 화면으로 돌아가요.
    private(set) var didWithdraw = false
    private(set) var payoutState: ApprovalPayoutState = .unknown
    /// 비용 결재를 최종 승인하면 "Founder에게 지급 요청을 보낼까요?" 를 물어요.
    private(set) var asksPayoutAfterDecision = false
    var isPayoutPromptPresented = false
    var isPayoutComposePresented = false

    let documentId: Int
    private let fetchApprovalDetailUseCase: FetchApprovalDetailUseCase
    private let decideApprovalUseCase: DecideApprovalUseCase
    private let addApprovalCommentUseCase: AddApprovalCommentUseCase
    private let withdrawApprovalUseCase: WithdrawApprovalUseCase
    /// 첨부 내려받기 · 미리보기
    let attachmentDownloader: AttachmentDownloadViewModel?
    private let user: AuthUser?
    private let fetchPayoutsUseCase: FetchPayoutsUseCase?

    init(
        documentId: Int,
        fetchApprovalDetailUseCase: FetchApprovalDetailUseCase,
        decideApprovalUseCase: DecideApprovalUseCase,
        addApprovalCommentUseCase: AddApprovalCommentUseCase,
        withdrawApprovalUseCase: WithdrawApprovalUseCase,
        attachmentDownloader: AttachmentDownloadViewModel? = nil,
        user: AuthUser? = nil,
        fetchPayoutsUseCase: FetchPayoutsUseCase? = nil
    ) {
        self.user = user
        self.fetchPayoutsUseCase = fetchPayoutsUseCase
        self.attachmentDownloader = attachmentDownloader
        self.documentId = documentId
        self.fetchApprovalDetailUseCase = fetchApprovalDetailUseCase
        self.decideApprovalUseCase = decideApprovalUseCase
        self.addApprovalCommentUseCase = addApprovalCommentUseCase
        self.withdrawApprovalUseCase = withdrawApprovalUseCase
    }

    var detail: ApprovalDetail? {
        state.value
    }

    /// 05-4 "방금 요청 · 결재선 1/3"
    var reviewMeta: String {
        guard let detail else { return "" }
        return "\(TSFormat.relative(detail.item.updatedAt)) 요청 · 결재선 \(detail.currentStep)/\(detail.approvers.count)"
    }

    /// 지급 요청을 보낼 수 있는 결재 — 최종 승인된 비용 결재 + FA · Admin
    var isPayoutTarget: Bool {
        guard let detail, user?.can(.requestPayout) == true else { return false }
        return detail.item.kind == .expense && detail.item.status == .approved
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await fetchApprovalDetailUseCase.execute(documentId: documentId))
            await loadPayout()
        } catch AppError.forbidden {
            state = .forbidden
        } catch {
            AppLog.record(error, context: "approval.detail")
            if state.value == nil { state = .failed(error) }
        }
    }

    // MARK: Founder 지급 요청

    func loadPayout() async {
        guard isPayoutTarget, let fetchPayoutsUseCase else { return }
        do {
            payoutState = try await fetchPayoutsUseCase.forApproval(documentId).map(ApprovalPayoutState.sent) ?? .notSent
        } catch AppError.notFound, AppError.forbidden {
            // 서버에 지급 요청 기능이 아직 없으면 카드를 숨겨요. (웹 `payoutsAvailable`)
            payoutState = .unavailable
        } catch {
            AppLog.record(error, context: "approval.payout")
            if payoutState == .unknown { payoutState = .unavailable }
        }
    }

    /// 처리 완료 알림을 닫을 때 — 지급 요청을 물어야 하면 true (화면을 닫지 않아요)
    func finishDecisionDialog() -> Bool {
        dialog = nil
        guard asksPayoutAfterDecision, payoutState == .notSent else { return false }
        asksPayoutAfterDecision = false
        isPayoutPromptPresented = true
        return true
    }

    func payoutSent(_ payout: PayoutRequest) {
        payoutState = .sent(payout)
        isPayoutComposePresented = false
        toastMessage = "Founder에게 지급 요청을 보냈어요."
    }

    // MARK: 05-9 승인 · 05-8 반려

    func approve() async {
        await decide(.approve, comment: commentDraft)
    }

    func reject() async {
        await decide(.reject, comment: rejectReason)
    }

    private func decide(_ decision: ApprovalDecision, comment: String) async {
        guard detail?.myApprovalId != nil, !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        do {
            let result = try await decideApprovalUseCase.execute(documentId: documentId, decision: decision, comment: comment)
            commentDraft = ""
            rejectReason = ""
            await load()
            // 비용 결재의 마지막 승인이면 Founder 에게 지급 요청을 보낼지 물어요.
            asksPayoutAfterDecision = decision == .approve && result.status == .approved && isPayoutTarget && payoutState == .notSent
            dialog = .completed(decision)
        } catch {
            dialog = nil
            AppLog.record(error, context: "approval.decide")
            toastMessage = error.userMessage
        }
    }

    // MARK: 의견 · 요청 취소

    func sendComment() async {
        guard !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        do {
            _ = try await addApprovalCommentUseCase.execute(documentId: documentId, body: commentDraft)
            commentDraft = ""
            toastMessage = "의견을 남겼어요."
            await load()
        } catch {
            AppLog.record(error, context: "approval.comment")
            toastMessage = error.userMessage
        }
    }

    func withdraw() async {
        guard !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        do {
            try await withdrawApprovalUseCase.execute(documentId: documentId)
            didWithdraw = true
        } catch {
            AppLog.record(error, context: "approval.withdraw")
            toastMessage = error.userMessage
        }
    }
}
