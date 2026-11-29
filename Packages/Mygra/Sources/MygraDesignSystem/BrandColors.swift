//
//  BrandColors.swift
//  MygraDesignSystem
//
//  The brand palette, defined in code (the app's asset catalog isn't visible to package
//  modules). Values match the original Assets.xcassets colorsets (Display P3). Available
//  both as `Color.mygraBlue` members and in `.foregroundStyle(.mygraBlue)` positions.
//

import SwiftUI

extension Color {
    public static let mygraBlue = Color(.displayP3, red: 0x6C / 255, green: 0xB8 / 255, blue: 0xF4 / 255)
    public static let mygraPurple = Color(.displayP3, red: 0x6E / 255, green: 0x60 / 255, blue: 0xFF / 255)
}

// MARK: - Accessible variants
//
// The brand blue (#6CB8F4) and purple (#6E60FF) are decorative colours: white on the
// blue is 2.1:1 and the blue on a light background is the same, short of the 4.5:1 that
// text needs. Use `mygraBlue` / `mygraPurple` for fills, glows and chart marks that
// carry no text, and these for anything people have to read:
//
//   • `*Ink`  — text, icons and tints drawn on the page background (light or dark).
//   • `*Fill` — fills that sit behind white text (buttons, the selected calendar day).
//
// Each has a normal value and one for Increase Contrast, and the ink also switches
// with Dark Mode. WCAG ratios (before → after, normal / Increase Contrast):
//   blueInk    on white 2.1 → 5.4 / 7.9    on #F2F2F7 1.9 → 4.9 / 7.1    dark on #2C2C2E 6.5 → 6.5 / 8.6
//   purpleInk  on white 4.4 → 5.7 / 7.6    on #F2F2F7 3.9 → 5.1 / 6.8    dark on #2C2C2E 3.2 → 5.2 / 7.1
//   blueFill   white text 2.1 → 4.8 / 7.9
//   purpleFill white text 4.4 → 4.8 / 7.6

extension Color {
    /// Brand blue for text and icons on the page background.
    public static let mygraBlueInk = Color.mygraAdaptive(
        light: 0x286EA6, dark: 0x6CB8F4, lightIncreased: 0x1F5580, darkIncreased: 0x9FD1F8
    )
    /// Brand purple for text and icons on the page background.
    public static let mygraPurpleInk = Color.mygraAdaptive(
        light: 0x5E52D9, dark: 0x9A90FF, lightIncreased: 0x4D43B2, darkIncreased: 0xB6B0FF
    )
    /// Brand blue for a fill that carries white text.
    public static let mygraBlueFill = Color.mygraAdaptive(
        light: 0x2B77B2, dark: 0x2B77B2, lightIncreased: 0x1F5580, darkIncreased: 0x1F5580
    )
    /// Brand purple for a fill that carries white text.
    public static let mygraPurpleFill = Color.mygraAdaptive(
        light: 0x6759F7, dark: 0x6759F7, lightIncreased: 0x4D43B2, darkIncreased: 0x4D43B2
    )

    /// A colour that follows Dark Mode and Increase Contrast. Values are sRGB hex.
    static func mygraAdaptive(light: UInt32, dark: UInt32, lightIncreased: UInt32, darkIncreased: UInt32) -> Color {
        #if canImport(UIKit)
        Color(UIColor { traits in
            let increased = traits.accessibilityContrast == .high
            let isDark = traits.userInterfaceStyle == .dark
            return UIColor(hex: isDark ? (increased ? darkIncreased : dark) : (increased ? lightIncreased : light))
        })
        #else
        Color(hex: light)
        #endif
    }

    #if !canImport(UIKit)
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    #endif
}

#if canImport(UIKit)
extension UIColor {
    fileprivate convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif

extension ShapeStyle where Self == Color {
    public static var mygraBlue: Color { Color.mygraBlue }
    public static var mygraPurple: Color { Color.mygraPurple }
    public static var mygraBlueInk: Color { Color.mygraBlueInk }
    public static var mygraPurpleInk: Color { Color.mygraPurpleInk }
    public static var mygraBlueFill: Color { Color.mygraBlueFill }
    public static var mygraPurpleFill: Color { Color.mygraPurpleFill }
}

@MainActor extension LinearGradient {
    /// The standard Mygra brand gradient (purple to blue, top-trailing to bottom-leading).
    public static var mygra: LinearGradient {
        LinearGradient(colors: [.mygraPurple, .mygraBlue], startPoint: .topTrailing, endPoint: .bottomLeading)
    }

    /// The brand gradient for fills that carry white text: same purple-to-blue sweep, but
    /// dark enough that white reads on every part of it.
    public static var mygraFill: LinearGradient {
        LinearGradient(colors: [.mygraPurpleFill, .mygraBlueFill], startPoint: .topTrailing, endPoint: .bottomLeading)
    }

    /// The brand gradient as a soft page wash.
    public static var mygraWash: LinearGradient {
        LinearGradient(
            colors: [Color.mygraPurple.opacity(0.25), Color.mygraBlue.opacity(0.25)],
            startPoint: .topTrailing,
            endPoint: .bottomLeading
        )
    }

    /// Horizontal purple → blue, for bars and other fills that carry no text.
    public static var mygraHorizontal: LinearGradient {
        LinearGradient(colors: [.mygraPurple, .mygraBlue], startPoint: .leading, endPoint: .trailing)
    }

    /// Horizontal purple → blue for text and icons, using the readable "ink" variants.
    public static var mygraInkHorizontal: LinearGradient {
        LinearGradient(colors: [.mygraPurpleInk, .mygraBlueInk], startPoint: .leading, endPoint: .trailing)
    }

    /// Horizontal purple → blue for a fill that carries white text.
    public static var mygraFillHorizontal: LinearGradient {
        LinearGradient(colors: [.mygraPurpleFill, .mygraBlueFill], startPoint: .leading, endPoint: .trailing)
    }
}

@MainActor extension AngularGradient {
    /// The Apple Intelligence rainbow ring.
    public static var appleIntelligence: AngularGradient {
        AngularGradient(
            colors: [.orange, .red, .purple, .blue, .purple, .red, .orange, .orange],
            center: .center,
            startAngle: .degrees(-90),
            endAngle: .degrees(270)
        )
    }
}
