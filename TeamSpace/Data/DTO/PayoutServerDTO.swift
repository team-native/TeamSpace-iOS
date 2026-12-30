import Foundation

/// `/payout-requests` 한 건 — 서버는 payload 를 그대로 돌려줘요. (웹 `toPayout`)
struct ServerPayoutDTO: Decodable {
    let id: String
    let code, approvalId, approvalTitle, title, purpose, payee, bankName, accountHolder, accountNumber, dueDate, memo: String
    let status: String
    let requestedBy, requestedAt, readBy, readAt, paidBy, paidAt, paidNote, holdReason, heldAt, canceledAt: String
    let amount: Int
    let paidAmount: Int?
    let files: [ServerApprovalDTO.File]
    let paidFiles: [ServerApprovalDTO.File]

    private enum CodingKeys: String, CodingKey {
        case id, code, approvalId, approvalTitle, title, purpose, payee, bankName, accountHolder, accountNumber, dueDate, memo, status
        case requestedBy, requestedAt, readBy, readAt, paidBy, paidAt, paidNote, holdReason, heldAt, canceledAt
        case amount, paidAmount, files, paidFiles
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) -> String {
            if let value = try? container.decodeIfPresent(String.self, forKey: key) { return value }
            if let number = try? container.decodeIfPresent(Int.self, forKey: key) { return String(number) }
            return ""
        }
        id = try container.decodeStringOrInt(forKey: .id)
        code = text(.code)
        approvalId = text(.approvalId)
        approvalTitle = text(.approvalTitle)
        title = text(.title)
        purpose = text(.purpose)
        payee = text(.payee)
        bankName = text(.bankName)
        accountHolder = text(.accountHolder)
        accountNumber = text(.accountNumber)
        dueDate = text(.dueDate)
        memo = text(.memo)
        status = text(.status)
        requestedBy = text(.requestedBy)
        requestedAt = text(.requestedAt)
        readBy = text(.readBy)
        readAt = text(.readAt)
        paidBy = text(.paidBy)
        paidAt = text(.paidAt)
        paidNote = text(.paidNote)
        holdReason = text(.holdReason)
        heldAt = text(.heldAt)
        canceledAt = text(.canceledAt)
        amount = container.money(.amount)
        paidAmount = container.contains(.paidAmount) && (try? container.decodeNil(forKey: .paidAmount)) == false ? container.money(.paidAmount) : nil
        files = (try? container.decodeIfPresent([ServerApprovalDTO.File].self, forKey: .files)) ?? []
        paidFiles = (try? container.decodeIfPresent([ServerApprovalDTO.File].self, forKey: .paidFiles)) ?? []
    }

    func toEntity() -> PayoutRequest {
        func attachments(_ files: [ServerApprovalDTO.File]) -> [FileAttachment] {
            files.map { FileAttachment(name: $0.filename, sizeText: FileAttachment.sizeText($0.size), fileId: FileAttachment.uploadId(id: $0.id, url: $0.url)) }
        }
        return PayoutRequest(
            id: id, code: code, approvalId: approvalId, approvalTitle: approvalTitle,
            title: title.isEmpty ? "제목 없는 지급 요청" : title,
            amount: amount, purpose: purpose, payee: payee, bankName: bankName, accountHolder: accountHolder,
            accountNumber: accountNumber, dueDate: dueDate, memo: memo, files: attachments(files),
            status: PayoutStatus(rawValue: status) ?? .waiting,
            requestedBy: requestedBy, requestedAt: ServerDate.parse(requestedAt),
            readBy: readBy, readAt: ServerDate.parse(readAt),
            paidBy: paidBy, paidAt: paidAt, paidAmount: paidAmount, paidNote: paidNote, paidFiles: attachments(paidFiles),
            holdReason: holdReason, heldAt: ServerDate.parse(heldAt), canceledAt: ServerDate.parse(canceledAt)
        )
    }
}

/// POST /payout-requests
struct ServerPayoutCreateRequestDTO: Encodable {
    let approvalId, title: String
    let amount: Int
    let purpose, payee, bankName, accountHolder, accountNumber, dueDate, memo: String
    let files: [String]

    init(_ draft: PayoutDraft) {
        approvalId = draft.approvalId
        title = draft.title
        amount = draft.amount
        purpose = draft.purpose
        payee = draft.payee
        bankName = draft.bankName
        accountHolder = draft.accountHolder
        accountNumber = draft.accountNumber
        dueDate = PayoutDay.string(draft.dueDate)
        memo = draft.memo
        files = draft.fileIds
    }
}

/// POST /payout-requests/{id}/paid
struct ServerPayoutPaidRequestDTO: Encodable {
    let paidAt: String
    let paidAmount: Int
    let note: String
    let files: [String] = []
}

/// POST hold · cancel
struct ServerPayoutReasonDTO: Codable {
    let reason: String
}

/// 지급 희망일 · 지급일 "YYYY-MM-DD" (서울 기준)
enum PayoutDay {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func string(_ date: Date) -> String { formatter.string(from: date) }
    static func date(_ text: String) -> Date? { formatter.date(from: text) }
}
