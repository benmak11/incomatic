//
//  DesignTokenContrastTests.swift
//  incomaticTests
//
//  incTextMute is body-text sized caption colour, so it owes WCAG AA's 4.5:1
//  against whatever it is drawn on. It shipped at 2.40 on light and 3.51 on
//  dark. These lock the fix in: the ratios are recomputed from the live token,
//  composited over the real surface tokens, so lightening either value fails
//  here rather than in review.
//
//  The sage pairings below do the same for D-1: white text on `incSageFill`
//  and sage text on `incSageDeep`.
//

import SwiftUI
import UIKit
import XCTest
@testable import Incomatic

@MainActor
final class DesignTokenContrastTests: XCTestCase {

    /// WCAG AA minimum for body text.
    private let minimumRatio = 4.5

    // MARK: - WCAG 2.1 math

    private func resolved(_ color: Color,
                          _ style: UIUserInterfaceStyle) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        let ui = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        _ = ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }

    /// Alpha-composite `fg` over an opaque `bg`. A translucent token's real
    /// contrast is the contrast of what the eye actually sees, not of the
    /// un-composited colour.
    private func composite(_ fg: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat),
                           over bg: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat))
    -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        (r: fg.r * fg.a + bg.r * (1 - fg.a),
         g: fg.g * fg.a + bg.g * (1 - fg.a),
         b: fg.b * fg.a + bg.b * (1 - fg.a),
         a: 1)
    }

    private func relativeLuminance(_ c: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat)) -> Double {
        func channel(_ v: CGFloat) -> Double {
            let v = Double(max(0, min(1, v)))
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
    }

    private func contrastRatio(_ foreground: Color,
                               on background: Color,
                               style: UIUserInterfaceStyle) -> Double {
        let bg = resolved(background, style)
        let fg = composite(resolved(foreground, style), over: bg)
        let a = relativeLuminance(fg), b = relativeLuminance(bg)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// `incSageBg` is translucent on dark (0x7FB29F at 15%), so it is not a
    /// surface in its own right: what the eye sees is the sage composited over
    /// whatever sits beneath it. Today that is always `incBg` - CalculatorTab
    /// hosts the Benefits section straight on the background - so that is the
    /// pairing this measures. Feeding incSageBg to the opaque sweep above
    /// instead would compare against its un-composited channels and report a
    /// ratio nobody can see.
    private func contrastRatio(_ foreground: Color,
                               onTranslucent surface: Color,
                               over base: Color,
                               style: UIUserInterfaceStyle) -> Double {
        let bg = composite(resolved(surface, style), over: resolved(base, style))
        let fg = composite(resolved(foreground, style), over: bg)
        let a = relativeLuminance(fg), b = relativeLuminance(bg)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    // MARK: - Guards

    /// Every opaque surface a caption can sit on. incTextMute has to clear the
    /// bar on all of them, not just the most flattering one.
    private let surfaces: [(name: String, color: Color)] = [
        ("incBg", .incBg),
        ("incSurface", .incSurface),
        ("incSurfaceWarm", .incSurfaceWarm),
    ]

    private func assertMeetsAA(_ token: Color,
                               named name: String,
                               style: UIUserInterfaceStyle,
                               styleName: String) {
        for surface in surfaces {
            let ratio = contrastRatio(token, on: surface.color, style: style)
            XCTAssertGreaterThanOrEqual(
                ratio, minimumRatio,
                "\(name) on \(surface.name) in \(styleName) is \(String(format: "%.2f", ratio)):1, "
                + "under the \(minimumRatio):1 AA minimum for body text")
        }
    }

    func test_incTextMuteMeetsAAInLightMode() {
        assertMeetsAA(.incTextMute, named: "incTextMute", style: .light, styleName: "light mode")
    }

    func test_incTextMuteMeetsAAInDarkMode() {
        assertMeetsAA(.incTextMute, named: "incTextMute", style: .dark, styleName: "dark mode")
    }

    /// incTextDim is the next step up the ramp. It already passed before the
    /// incTextMute fix; keeping it here stops a future palette sweep from
    /// regressing the token nobody was looking at.
    func test_incTextDimMeetsAAInBothModes() {
        assertMeetsAA(.incTextDim, named: "incTextDim", style: .light, styleName: "light mode")
        assertMeetsAA(.incTextDim, named: "incTextDim", style: .dark, styleName: "dark mode")
    }

    /// The Benefits section draws its `$` prefix in incTextMute on an
    /// incSageBg row (BenefitsSection.swift), which the opaque-surface sweep
    /// does not reach. It clears AA today on both modes; this stops the row
    /// being moved onto a card, where dark silently drops to 4.19 on
    /// incSurface and 3.95 on incSurfaceWarm, without anything going red.
    func test_incTextMuteMeetsAAOnSageBackground() {
        for (style, styleName) in [(UIUserInterfaceStyle.light, "light mode"),
                                   (UIUserInterfaceStyle.dark, "dark mode")] {
            let ratio = contrastRatio(.incTextMute,
                                      onTranslucent: .incSageBg,
                                      over: .incBg,
                                      style: style)
            XCTAssertGreaterThanOrEqual(
                ratio, minimumRatio,
                "incTextMute on incSageBg over incBg in \(styleName) is "
                + "\(String(format: "%.2f", ratio)):1, "
                + "under the \(minimumRatio):1 AA minimum for body text")
        }
    }

    // MARK: - Sage (D-1)

    /// `incSage` is deliberately not covered: the fix was to stop painting
    /// white on it, not to darken an accent 44 files read as a foreground.
    private let whiteTextAlphas: [Double] = [1.0, 0.95]

    func test_whiteTextMeetsAAOnSageFills() {
        for (style, styleName) in [(UIUserInterfaceStyle.light, "light mode"),
                                   (UIUserInterfaceStyle.dark, "dark mode")] {
            for alpha in whiteTextAlphas {
                let ratio = contrastRatio(Color.white.opacity(alpha),
                                          on: .incSageFill,
                                          style: style)
                XCTAssertGreaterThanOrEqual(
                    ratio, minimumRatio,
                    "white at \(alpha) alpha on incSageFill in \(styleName) is "
                    + "\(String(format: "%.2f", ratio)):1, "
                    + "under the \(minimumRatio):1 AA minimum for body text")
            }
        }
    }

    /// Where sage text moved. The swap was aimed at light mode, but the token
    /// owes AA on every surface in both.
    func test_incSageDeepMeetsAAInBothModes() {
        assertMeetsAA(.incSageDeep, named: "incSageDeep", style: .light, styleName: "light mode")
        assertMeetsAA(.incSageDeep, named: "incSageDeep", style: .dark, styleName: "dark mode")
    }

    /// The percent chips and the Calculator dock's recalculate pill draw
    /// `incSageDeep` on an `incSageBg` capsule, which is translucent on dark.
    func test_incSageDeepMeetsAAOnSageBackground() {
        for (style, styleName) in [(UIUserInterfaceStyle.light, "light mode"),
                                   (UIUserInterfaceStyle.dark, "dark mode")] {
            let ratio = contrastRatio(.incSageDeep,
                                      onTranslucent: .incSageBg,
                                      over: .incBg,
                                      style: style)
            XCTAssertGreaterThanOrEqual(
                ratio, minimumRatio,
                "incSageDeep on incSageBg over incBg in \(styleName) is "
                + "\(String(format: "%.2f", ratio)):1, "
                + "under the \(minimumRatio):1 AA minimum for body text")
        }
    }

    /// The payday hero's primary button is `Color.white` in both appearances,
    /// so its label is measured against white in both.
    func test_sageFillAsLabelOnWhiteMeetsAA() {
        for (style, styleName) in [(UIUserInterfaceStyle.light, "light mode"),
                                   (UIUserInterfaceStyle.dark, "dark mode")] {
            let ratio = contrastRatio(.incSageFill, on: .white, style: style)
            XCTAssertGreaterThanOrEqual(
                ratio, minimumRatio,
                "incSageFill on a white chip in \(styleName) is "
                + "\(String(format: "%.2f", ratio)):1, "
                + "under the \(minimumRatio):1 AA minimum for body text")
        }
    }

    /// Everything above measures `incSageFill` alone, so a sweep that set it
    /// equal to `incSage` would put every button back under AA and stay green.
    func test_sageFillStaysDarkerThanSage() {
        for (style, styleName) in [(UIUserInterfaceStyle.light, "light mode"),
                                   (UIUserInterfaceStyle.dark, "dark mode")] {
            let fill = contrastRatio(.white, on: .incSageFill, style: style)
            let sage = contrastRatio(.white, on: .incSage, style: style)
            XCTAssertGreaterThan(fill, sage,
                                 "incSageFill no longer carries white better than incSage in "
                                 + "\(styleName) - the fill token stopped doing its job")
        }
    }

    /// The ramp only reads as a ramp if mute stays lighter than dim. Without
    /// this, "fix the contrast" could be satisfied by collapsing the two.
    func test_muteStaysLighterThanDim() {
        for (style, styleName) in [(UIUserInterfaceStyle.light, "light mode"),
                                   (UIUserInterfaceStyle.dark, "dark mode")] {
            let mute = contrastRatio(.incTextMute, on: .incBg, style: style)
            let dim = contrastRatio(.incTextDim, on: .incBg, style: style)
            XCTAssertLessThan(mute, dim,
                              "incTextMute is no longer lighter than incTextDim in "
                              + "\(styleName) - the text ramp collapsed")
        }
    }
}
