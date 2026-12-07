import SwiftUI

/// Figma 아이콘 → SF Symbols 매핑 (탭바 아이콘은 Figma 원본 SVG)
enum TSIcon: String {
    case mail = "envelope"
    case eye = "eye"
    case eyeSlash = "eye.slash"
    case check = "checkmark"
    case info = "exclamationmark.circle"
    case chevronLeft = "ic-chevron-left"
    case chevronDown = "chevron.down"
    case shield = "checkmark.shield"
    case clock = "clock"
    case users = "person.2"
    case plus = "plus"
    case close = "xmark"
    case sparkles = "sparkles"
    case pencil = "pencil"
    case ellipsis = "ellipsis"
    case circle = "circle"
    case mapPin = "mappin.and.ellipse"
    // 10 게시판
    case pin = "pin"
    case heart = "heart"
    case photo = "photo"
    case anonymous = "theatermasks"
    // 06-3 템플릿 상세 — Figma 원본 SVG
    case templateBack = "template-back"
    case templateField = "template-field"
    case templateReason = "template-reason"
    case templateUsers = "template-users"
    case templateCompose = "template-compose"
    // 02 알림 — Figma 원본 SVG
    case clipboard = "ic-clipboard"
    case creditCard = "ic-credit-card"
    case calendar = "ic-calendar"
    case bookOpen = "ic-book-open"
    case bell = "ic-bell"
    case checkCircle = "ic-check-circle"
    case settings = "ic-settings"
    // 02-6 · 02-7 · 02-9 알림 권한 · 설정 — Figma 원본 SVG
    case bellRing = "ic-bell-ring"
    case bellOff = "ic-bell-off"
    case clipboardCheck = "ic-clipboard-check"
    case wallet = "ic-wallet"
    case megaphone = "ic-megaphone"
    case infoCircle = "ic-info"
    case checkSmall = "ic-check-small"
    case moon = "ic-moon"
    // 02-1 홈 — Figma 원본 SVG
    case chevronRight = "ic-chevron-right"
    case arrowRight = "ic-arrow-right"
    // 03 팀원 — Figma 원본 SVG
    case search = "ic-search"
    case link = "ic-link"
    case mailOutline = "ic-mail"
    case message = "ic-message"
    case organization = "ic-org"
    // 04 재무 — Figma 원본 SVG
    case lock = "ic-lock"
    case file = "ic-file"
    case filter = "ic-filter"

    // 14 공통 상태
    case listPlus = "ic-list-plus"
    case searchX = "ic-search-x"
    case cloudAlert = "ic-cloud-alert"
    case circleX = "ic-circle-x"
    case loader = "ic-loader"
    // 하단 탭바 — Figma 원본 SVG (Resources/Assets.xcassets/Icons)
    case tabHome = "tab-home"
    case tabFinance = "tab-finance"
    case tabApproval = "tab-approval"
    case tabDocuments = "tab-documents"
    case tabWorkspace = "tab-workspace"
    case tabCommunity = "tab-community"
    // 커뮤니티 메뉴
    case lightbulb = "lightbulb"
    case questionCircle = "questionmark.circle"

    /// Figma 에서 가져온 SVG 에셋 아이콘
    private static let assetIcons: Set<TSIcon> = [
        .templateBack, .templateField, .templateReason, .templateUsers, .templateCompose,
        .chevronLeft, .clipboard, .creditCard, .calendar, .bookOpen, .bell, .checkCircle, .settings,
        .bellRing, .bellOff, .clipboardCheck, .wallet, .megaphone, .infoCircle, .checkSmall, .moon,
        .chevronRight, .arrowRight, .search, .link, .mailOutline, .message, .organization, .lock, .file, .filter,
        .listPlus, .searchX, .cloudAlert, .circleX, .loader,
        .tabHome, .tabFinance, .tabApproval, .tabDocuments, .tabWorkspace, .tabCommunity
    ]

    var image: Image {
        if Self.assetIcons.contains(self) {
            return Image(rawValue).renderingMode(.template)
        }
        return Image(systemName: rawValue)
    }

    /// 크기 토큰에 맞춰 그립니다. (SVG 에셋 · SF Symbol 모두 같은 방법으로 사용)
    @ViewBuilder
    func sized(_ size: TSIconSize, weight: Font.Weight = .regular) -> some View {
        if Self.assetIcons.contains(self) {
            image
                .resizable()
                .scaledToFit()
                .frame(width: size.size, height: size.size)
        } else {
            image.tsIconSize(size, weight: weight)
        }
    }
}
