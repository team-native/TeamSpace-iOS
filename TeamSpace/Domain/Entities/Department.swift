import Foundation

/// 소속 부서. 서버 값(rawValue)과 화면 표시 이름을 분리합니다.
enum Department: String, UnknownCaseDecodable, Hashable, CaseIterable {
    case leader = "Leader"
    case nativeOps = "NativeOps"
    case pmo = "PMO"
    case fa = "FA"
    case design = "Design"
    case dev = "Dev"
    case unknown = "UNKNOWN"

    static let unknownCase: Department = .unknown

    /// 서버 공식 부서(`OFFICIAL_DEPARTMENTS`) — 가입 요청 · 멤버 관리에서 고를 수 있는 값.
    /// 서버는 이 목록 밖의 부서를 422 로 막아요. 로그인 뒤에는 `GET /departments` 를 먼저 쓰고, 실패하거나
    /// 로그인 전(가입 요청)일 때 이 값을 써요.
    static let official: [String] = [
        "Founder", "NativeOps", "FA", "NativeLab", "IT", "iOS", "Android",
        "Flutter", "Frontend", "Backend", "DevOps", "Design & Client"
    ]

    /// 화면 표시 이름 — Figma 01-5 소속 부서 선택 기준
    var displayName: String {
        switch self {
        case .leader: return "Leader"
        case .nativeOps: return "OL"
        case .pmo: return "PMO"
        case .fa: return "FA"
        case .design: return "Native"
        case .dev: return "NativeLab"
        case .unknown: return "기타"
        }
    }
}
