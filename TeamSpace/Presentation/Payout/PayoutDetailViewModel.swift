import Foundation
import Observation

/// 지급 요청 상세 — Founder 는 확인 · 지급 완료 · 보류, FA 는 취소 (웹 /inhouse/payouts/{id})
@Observable
@MainActor
final class PayoutDetailViewModel {
    enum Sheet: String, Identifiable {
        case paid, hold, cancel
        var id: String { rawValue }
    }

    private(set) var state: ViewState<PayoutRequest> = .idle
    private(set) var isProcessing = false
    var sheet: Sheet?
    var toastMessage: String?
    var errorMessage: String?
    // 지급 완료 · 보류 · 취소 입력
    var paidAt = Date()
    var paidAmountText = ""
    var paidNote = ""
    var reasonText = ""
    /// 이체 확인증 — 지급 완료 시트를 열 때마다 새로 받아요.
    private(set) var paidFiles: PayoutFileUploader
    private let uploadFileUseCase: UploadFileUseCase?

    let payoutId: String
    let user: AuthUser
    private let fetchPayoutsUseCase: FetchPayoutsUseCase
    private let managePayoutUseCase: ManagePayoutUseCase
    let attachmentDownloader: AttachmentDownloadViewModel?
    private var readSent = false

    init(
        payoutId: String,
        user: AuthUser,
        fetchPayoutsUseCase: FetchPayoutsUseCase,
        managePayoutUseCase: ManagePayoutUseCase,
        attachmentDownloader: AttachmentDownloadViewModel? = nil,
        uploadFileUseCase: UploadFileUseCase? = nil
    ) {
        self.uploadFileUseCase = uploadFileUseCase
        paidFiles = PayoutFileUploader(uploadFileUseCase: uploadFileUseCase)
        self.payoutId = payoutId
        self.user = user
        self.fetchPayoutsUseCase = fetchPayoutsUseCase
        self.managePayoutUseCase = managePayoutUseCase
        self.attachmentDownloader = attachmentDownloader
    }

    var payout: PayoutRequest? { state.value }
    var isFounder: Bool { user.can(.handlePayout) }

    /// Founder 가 지급 · 보류할 수 있을 때
    var canHandle: Bool {
        guard let payout, isFounder else { return false }
        return payout.status.isOpen
    }

    var canResume: Bool { isFounder && payout?.status == .held }

    /// FA · Admin 은 지급 완료 · 취소 전까지 취소할 수 있어요.
    var canCancel: Bool {
        guard let payout, user.can(.requestPayout) else { return false }
        return payout.status.isOpen || payout.status == .held
    }

    var paidAmount: Int { Int(paidAmountText.filter(\.isNumber)) ?? 0 }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let payout = try await fetchPayoutsUseCase.detail(id: payoutId)
            state = .loaded(payout)
            await markReadIfNeeded(payout)
        } catch AppError.forbidden {
            state = .forbidden
        } catch AppError.notFound {
            state = .empty
        } catch {
            AppLog.record(error, context: "payout.detail")
            if state.value == nil { state = .failed(error) }
        }
    }

    /// Founder 가 처음 열면 확인함으로 바꿔서 FA 가 읽었는지 알 수 있게 해요.
    private func markReadIfNeeded(_ payout: PayoutRequest) async {
        guard isFounder, payout.status == .waiting, !readSent else { return }
        readSent = true
        if let updated = try? await managePayoutUseCase.execute(.read, id: payoutId) {
            state = .loaded(updated)
        }
    }

    func open(_ sheet: Sheet) {
        reasonText = ""
        if sheet == .paid, let payout {
            paidAt = Date()
            paidAmountText = String(payout.amount)
            paidNote = ""
            paidFiles = PayoutFileUploader(uploadFileUseCase: uploadFileUseCase)
        }
        self.sheet = sheet
    }

    func submit(_ sheet: Sheet) async {
        switch sheet {
        case .paid:
            await run(.paid(PayoutPaidInput(paidAt: paidAt, paidAmount: paidAmount, note: paidNote.trimmingCharacters(in: .whitespacesAndNewlines), fileIds: paidFiles.fileIds)), done: "지급 완료로 처리했어요.")
        case .hold:
            await run(.hold(reason: reasonText), done: "지급을 보류했어요.")
        case .cancel:
            await run(.cancel(reason: reasonText), done: "지급 요청을 취소했어요.")
        }
    }

    func resume() async {
        await run(.resume, done: "보류를 풀었어요.")
    }

    private func run(_ action: ManagePayoutUseCase.Action, done: String) async {
        guard !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        do {
            state = .loaded(try await managePayoutUseCase.execute(action, id: payoutId))
            sheet = nil
            toastMessage = done
        } catch {
            AppLog.record(error, context: "payout.action")
            errorMessage = error.userMessage
        }
    }
}
