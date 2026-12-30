import Foundation
import Observation

/// Founder 지급 요청 양식 — 승인된 비용 결재 내용을 미리 채워서 보내요. (웹 `PayoutRequestModal`)
@Observable
@MainActor
final class PayoutComposeViewModel {
    var title: String
    var amountText: String
    var purpose: String
    var payee: String
    var bankName = ""
    var accountHolder: String
    var accountNumber = ""
    var dueDate = Date()
    var memo = ""
    private(set) var isSending = false
    var errorMessage: String?
    /// 보내고 나면 결재 상세로 돌려줘요.
    private(set) var sent: PayoutRequest?

    let approval: ApprovalDetail
    /// 결재에 붙은 견적서 · 영수증을 미리 넣어 두고, 더 올리거나 뺄 수 있어요.
    let files: PayoutFileUploader
    private let managePayoutUseCase: ManagePayoutUseCase

    init(approval: ApprovalDetail, managePayoutUseCase: ManagePayoutUseCase, uploadFileUseCase: UploadFileUseCase? = nil) {
        self.approval = approval
        self.managePayoutUseCase = managePayoutUseCase
        files = PayoutFileUploader(files: approval.attachments.filter(\.canDownload), uploadFileUseCase: uploadFileUseCase)
        title = approval.item.title
        amountText = approval.item.amount.map(String.init) ?? ""
        purpose = approval.reason
        payee = approval.item.requesterName
        accountHolder = approval.item.requesterName
    }

    var amount: Int { Int(amountText.filter(\.isNumber)) ?? 0 }


    var draft: PayoutDraft {
        PayoutDraft(
            approvalId: String(approval.item.id), title: title, amount: amount, purpose: purpose, payee: payee,
            bankName: bankName, accountHolder: accountHolder, accountNumber: accountNumber, dueDate: dueDate, memo: memo,
            fileIds: files.fileIds
        )
    }

    var canSend: Bool { draft.isReady && !isSending && !files.isUploading }

    func send() async {
        guard canSend else { return }
        isSending = true
        defer { isSending = false }
        do {
            sent = try await managePayoutUseCase.create(draft)
        } catch {
            AppLog.record(error, context: "payout.create")
            errorMessage = error.userMessage
        }
    }
}
