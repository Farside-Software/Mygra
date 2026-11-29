//
//  ReduceMotion.swift
//  MygraDesignSystem
//
//  One shared place that honours the Reduce Motion accessibility setting. With it on,
//  springs, slides, scales and looping effects do not play: state changes are instant,
//  or a short cross-fade where something appears or disappears.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public enum MygraMotion {
    /// The cross-fade used in place of a spring or a move when Reduce Motion is on.
    public static let fade: Animation = .easeInOut(duration: 0.2)

    /// Whether the system's Reduce Motion setting is on. For code that has no view
    /// environment (state changes inside `withAnimation`); views read the environment.
    public static var isReduced: Bool {
        #if canImport(UIKit) && !os(watchOS)
        UIAccessibility.isReduceMotionEnabled
        #else
        false
        #endif
    }

    /// `withAnimation` that plays a short fade instead of `animation` under Reduce Motion.
    @discardableResult
    public static func withAnimation<R>(_ animation: Animation? = .default, _ body: () throws -> R) rethrows -> R {
        try SwiftUI.withAnimation(isReduced ? fade : animation, body)
    }

    /// The animation to use given the Reduce Motion setting: unchanged when motion is
    /// allowed, otherwise `nil` (instant) or a plain fade when `fade` is true.
    public static func animation(_ animation: Animation?, reduceMotion: Bool, fade: Bool = false) -> Animation? {
        guard reduceMotion else { return animation }
        return fade && animation != nil ? Self.fade : nil
    }
}

private struct MygraAnimationModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let fade: Bool
    let value: V

    func body(content: Content) -> some View {
        content.animation(MygraMotion.animation(animation, reduceMotion: reduceMotion, fade: fade), value: value)
    }
}

private struct MygraTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let transition: AnyTransition

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : transition)
    }
}

private struct MygraRepeatingPulseModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isActive: Bool

    func body(content: Content) -> some View {
        content.symbolEffect(.pulse, options: .repeating, isActive: isActive && !reduceMotion)
    }
}

private struct MygraSymbolEffectModifier<E: DiscreteSymbolEffect & SymbolEffect, V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let effect: E
    let value: V

    func body(content: Content) -> some View {
        content.symbolEffect(effect, options: .nonRepeating, value: reduceMotion ? nil : value)
    }
}

private struct MygraNumericTextModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.contentTransition(reduceMotion ? .identity : .numericText())
    }
}

public extension View {
    /// `animation(_:value:)` that plays nothing (or a fade) when Reduce Motion is on.
    func mygraAnimation<V: Equatable>(_ animation: Animation?, fade: Bool = false, value: V) -> some View {
        modifier(MygraAnimationModifier(animation: animation, fade: fade, value: value))
    }

    /// `transition(_:)` that becomes a plain fade when Reduce Motion is on.
    func mygraTransition(_ transition: AnyTransition) -> some View {
        modifier(MygraTransitionModifier(transition: transition))
    }

    /// A looping pulse on an SF Symbol that stops under Reduce Motion.
    func mygraPulse(isActive: Bool = true) -> some View {
        modifier(MygraRepeatingPulseModifier(isActive: isActive))
    }

    /// A one-shot SF Symbol effect (bounce, wiggle) that does not play under Reduce Motion.
    func mygraSymbolEffect<E: DiscreteSymbolEffect & SymbolEffect, V: Equatable>(_ effect: E, value: V) -> some View {
        modifier(MygraSymbolEffectModifier(effect: effect, value: value))
    }

    /// The rolling-digits transition for changing numbers; the digits swap instantly
    /// under Reduce Motion.
    func mygraNumericText() -> some View {
        modifier(MygraNumericTextModifier())
    }
}
