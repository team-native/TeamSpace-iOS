import SwiftUI
import UIKit

/// 타이포그래피 토큰. 사용: `.tsFont(.title3)`
enum TSFontStyle {
    case display        // 34 Bold — 큰 금액
    case amount         // 30 Bold
    case title1         // 28 Bold
    case title2         // 24 Bold
    case title3         // 22 Bold
    case stateTitle     // 21 Bold — 14-4 불러오기 오류 제목
    case title4         // 19 Bold — 14-1 빈 화면 제목
    case logo           // 21 Bold — 브랜드 로고
    case headline       // 17 Bold
    case subheadline    // 16 Bold
    case bodyLarge      // 16 Regular — 메뉴 항목
    case body           // 15 Regular
    case bodyBold       // 15 Bold
    case callout        // 14 Regular
    case calloutBold    // 14 Bold
    case footnote       // 13 Regular
    case footnoteMedium // 13 Medium
    case footnoteBold   // 13 Bold
    case caption        // 12 Regular
    case captionMedium  // 12 Medium
    case captionBold    // 12 Bold
    case caption2       // 11 Regular
    case caption2Bold   // 11 Bold
    case micro          // 10 Bold
    case tabLabel         // 10.5 Medium — 하단 탭바
    case tabLabelSelected // 10.5 Bold — 하단 탭바 선택

    var size: CGFloat {
        switch self {
        case .display: return 34
        case .amount: return 30
        case .title1: return 28
        case .title2: return 24
        case .title3: return 22
        case .stateTitle: return 21
        case .title4: return 19
        case .logo: return 21
        case .headline: return 17
        case .subheadline, .bodyLarge: return 16
        case .body, .bodyBold: return 15
        case .callout, .calloutBold: return 14
        case .footnote, .footnoteMedium, .footnoteBold: return 13
        case .caption, .captionMedium, .captionBold: return 12
        case .caption2, .caption2Bold: return 11
        case .micro: return 10
        case .tabLabel, .tabLabelSelected: return 10.5
        }
    }

    var weight: Font.Weight {
        switch self {
        case .bodyLarge, .body, .callout, .footnote, .caption, .caption2:
            return .regular
        case .footnoteMedium, .captionMedium, .tabLabel:
            return .medium
        default:
            return .bold
        }
    }

    var font: Font {
        .system(size: size, weight: weight)
    }
}

extension TSFontStyle {
    /// 하단 탭바 글자는 시스템 탭바처럼 크기를 고정하고, 길게 누르면 크게 보여줘요.
    var scalesWithDynamicType: Bool {
        self != .tabLabel && self != .tabLabelSelected
    }

    /// 시스템 글자 크기에 따라 커지는 비율 기준 (COMMON-08 접근성)
    private var textStyle: UIFont.TextStyle {
        switch size {
        case 28...: return .largeTitle
        case 20..<28: return .title3
        case 13..<20: return .body
        default: return .caption1
        }
    }

    /// 지금 시스템 글자 크기에 맞춘 글꼴. 기본 크기(large)에서는 Figma 값 그대로예요.
    func font(for dynamicTypeSize: DynamicTypeSize) -> Font {
        .system(size: scaledSize(for: dynamicTypeSize), weight: weight)
    }

    /// 여러 줄일 때 줄 사이 — 한글이 붙어 보이지 않게 제목은 글자 크기의 25%, 본문은 40%
    func lineSpacing(for dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        let ratio: CGFloat = size >= 19 ? 0.25 : 0.4
        return (scaledSize(for: dynamicTypeSize) * ratio).rounded()
    }

    func scaledSize(for dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        guard scalesWithDynamicType else { return size }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return UIFontMetrics(forTextStyle: textStyle).scaledValue(for: size, compatibleWith: traits)
    }
}

private struct TSFontModifier: ViewModifier {
    let style: TSFontStyle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .font(style.font(for: dynamicTypeSize))
            .lineSpacing(style.lineSpacing(for: dynamicTypeSize))
    }
}

extension View {
    /// 시스템 글자 크기(Dynamic Type)를 따라 커져요.
    func tsFont(_ style: TSFontStyle) -> some View {
        modifier(TSFontModifier(style: style))
    }
}

extension Font {
    static func ts(_ style: TSFontStyle) -> Font {
        style.font
    }
}
