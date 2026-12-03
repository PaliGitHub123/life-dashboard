import SwiftUI

/// Design tokens, mirrored 1:1 from the web app (`web/src/assets/main.css`)
/// and IOS_PLAN.md section 2. No colors or measurements outside this file.
enum Theme {
    enum ColorToken {
        static let bg = Color(hex: 0xF3F1EA)
        static let bgRaised = Color(hex: 0xFBFAF7)
        static let ink = Color(hex: 0x131311)
        static let ink2 = Color(hex: 0x55534E)
        static let ink3 = Color(hex: 0x8A877F)
        static let line = Color(hex: 0xD9D5CA)
        static let red = Color(hex: 0xD71921)
        static let redInk = Color(hex: 0xB3141B)
        static let yellow = Color(hex: 0xF0B429)
        static let inkOnInk = Color(hex: 0xF3F1EA, alpha: 0.7)
    }

    enum Spacing {
        static let s1: CGFloat = 4
        static let s2: CGFloat = 8
        static let s3: CGFloat = 12
        static let s4: CGFloat = 16
        static let s5: CGFloat = 24
        static let s6: CGFloat = 32
    }

    enum Radius {
        static let control: CGFloat = 3
        static let checkbox: CGFloat = 7
    }

    enum FontSize {
        static let sm: CGFloat = 13
        static let base: CGFloat = 15
        static let input: CGFloat = 16
        static let lg: CGFloat = 18
        static let xl: CGFloat = 30
    }

    static let navHeight: CGFloat = 58
    static let touchTarget: CGFloat = 44
    static let focusBarTimeSize: CGFloat = 28

    static let displayFont = "Space Grotesk"

    /// Display font for headlines and all numerals (web: `--font-display`).
    static func display(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(displayFont, size: size).weight(weight)
    }

    /// Body font (web: `system-ui` -> SF on iOS).
    static func body(_ size: CGFloat = FontSize.base, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
