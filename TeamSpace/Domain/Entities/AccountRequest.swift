import Foundation

/// 01-2 인하우스 계정 요청 입력값
struct AccountRequestForm: Equatable {
    var name: String = ""
    var email: String = ""
    /// 서버 공식 부서 이름 (`Department.official`)
    var department: String?
    var password: String = ""
    /// 아래는 선택 입력 — 비워 두면 보내지 않아요.
    var major: String = ""
    var cohort: String = ""
    var message: String = ""

    static let messageLimit = 200

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespaces)
    }

    var isEmailValid: Bool {
        let parts = email.trimmingCharacters(in: .whitespaces).split(separator: "@")
        return parts.count == 2 && parts[1].contains(".")
    }

    /// 영문 · 숫자 포함 8자 이상
    var isPasswordValid: Bool {
        let hasLetter = password.contains { $0.isLetter }
        let hasNumber = password.contains { $0.isNumber }
        return password.count >= 8 && hasLetter && hasNumber
    }

    var isSubmittable: Bool {
        !trimmedName.isEmpty && isEmailValid && department != nil && isPasswordValid
            && message.count <= Self.messageLimit
    }
}

enum AccountRequestStatus: String, UnknownCaseDecodable {
    case reviewing = "REVIEWING"
    case approved = "APPROVED"
    case rejected = "REJECTED"
    case unknown = "UNKNOWN"

    static let unknownCase: AccountRequestStatus = .unknown

    /// 서버는 막 접수된 요청을 `PENDING` 으로 보내요 — 화면에선 "검토 중"
    init(serverValue: String) {
        switch serverValue.uppercased() {
        case "PENDING", "REVIEWING": self = .reviewing
        default: self = AccountRequestStatus(rawValue: serverValue.uppercased()) ?? .unknown
        }
    }
}

/// 01-3 요청 완료 화면에 보여줄 접수 결과
struct AccountRequestReceipt: Hashable {
    let name: String
    let email: String
    let department: String
    let status: AccountRequestStatus
    let requestedAt: Date
}
