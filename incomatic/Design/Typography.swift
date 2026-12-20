//
//
//  Typography.swift
//  incomatic
//
//  Created by Ben Makusha on 12/20/2026
//
//  The type scale. Seven tokens, each built on an Apple text style so it
//  scales with Dynamic Type, exposed on `Font` the way DesignTokens exposes
//  colours on `Color`.
//
//  Some tokens already carry a weight: `incMoneyHero` and `incTitle` are
//  `.medium`, `incFigure` and `incLabel` are `.bold`, and `incHeading` is
//  semibold by way of `.headline`. Do not add a bold twin of a token; compose
//  with `.weight()`, which replaces whatever the token carries. Adding twins is
//  how the raw-size drift started.
//
//  `.caption` (12), `.body` and `.callout` (17) are deliberately absent. They
//  sit about a point from neighbours already here, and having both back is
//  exactly the six-spellings-of-one-size problem this file exists to remove.
//

import SwiftUI
import UIKit

extension Font {
    /// The one big number on a screen.
    static let incMoneyHero = Font.system(.largeTitle, design: .serif, weight: .medium)
    /// Page and section titles.
    static let incTitle     = Font.system(.title, design: .serif, weight: .medium)
    /// A money or count figure inside a card.
    static let incFigure    = Font.system(.title2, weight: .bold).monospacedDigit()
    /// Row titles and inline headings.
    static let incHeading   = Font.system(.headline)
    /// Default reading size.
    static let incBody      = Font.system(.subheadline)
    /// Supporting detail under a body line.
    static let incSecondary = Font.system(.footnote)
    /// Small caps-style label. Always apply it with `.incLabelStyle()`: setting
    /// the token as a bare font drops the tracking, so the TypographyTests
    /// guard fails on any site that does.
    static let incLabel     = Font.system(.caption2, weight: .bold)
}

extension View {
    /// `incLabel` plus the tracking the caps labels carry. SwiftUI puts
    /// tracking on the view rather than the `Font`, so the token needs both
    /// halves; this keeps that one call instead of two at every site.
    ///
    /// It sets the font, so a later `.font()` on the same view silently wins.
    /// Apply it last.
    func incLabelStyle() -> some View {
        font(.incLabel).tracking(0.6)
    }

    /// A font at a custom base size that still scales with Dynamic Type, for
    /// the few sites the scale cannot express: hero figures above largeTitle,
    /// and SF Symbols that sit beside text. `style` is the curve the size
    /// scales along, so pick the text style nearest the base size.
    ///
    /// Prefer this to a `// glyph` exemption for any symbol next to a label:
    /// `// glyph` freezes the symbol while the label beside it grows.
    func incScaledFont(_ base: CGFloat,
                       relativeTo style: Font.TextStyle,
                       weight: Font.Weight = .regular,
                       design: Font.Design = .default) -> some View {
        modifier(IncScaledFont(base, relativeTo: style, weight: weight, design: design))
    }

    /// A fixed-height box that has to keep containing its text as type grows.
    /// Use instead of a bare `.frame(height:)` around a label. `style` should
    /// match the label's own token, or the box scales on the wrong curve.
    func incTextHeight(_ base: CGFloat, relativeTo style: Font.TextStyle = .body) -> some View {
        modifier(IncTextHeight(base, relativeTo: style))
    }

    /// Stop Dynamic Type past `limit`, for geometry that cannot grow with it:
    /// ring and donut centres, glyph badges, the calendar grid.
    func incMaxTypeSize(_ limit: DynamicTypeSize) -> some View {
        dynamicTypeSize(...limit)
    }
}

private struct IncScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(_ base: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: base, relativeTo: style)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

private struct IncTextHeight: ViewModifier {
    @ScaledMetric private var height: CGFloat

    init(_ base: CGFloat, relativeTo style: Font.TextStyle) {
        _height = ScaledMetric(wrappedValue: base, relativeTo: style)
    }

    func body(content: Content) -> some View {
        content.frame(height: height)
    }
}

/// The UIKit text style behind each token. A SwiftUI `Font` cannot be
/// inspected, so the legibility-floor test reads the scale from here.
enum IncTypeScale {
    static let styles: [(token: String, style: UIFont.TextStyle)] = [
        ("incMoneyHero", .largeTitle),
        ("incTitle",     .title1),
        ("incFigure",    .title2),
        ("incHeading",   .headline),
        ("incBody",      .subheadline),
        ("incSecondary", .footnote),
        ("incLabel",     .caption2),
    ]
}
