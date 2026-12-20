//
//
//  IncValueRow.swift
//  incomatic
//
//  Created by Ben Makusha on 12/20/2026
//
//  The label-left / value-right money row, used across the breakdown and
//  detail screens. Scaling the type without reflowing would truncate the
//  value, so at accessibility sizes the row becomes a leading-aligned stack.
//
//  Not ViewThatFits: the horizontal candidate contains a Spacer, so it always
//  measures as fitting and the reflow silently never happens.
//
//  Below the reflow point the value still has to survive a narrow row, so it
//  takes layout priority and one line: the label wraps or truncates first and
//  the number is never split across lines.
//

import SwiftUI

struct IncValueRow: View {
    enum Emphasis {
        /// Plain line inside a card.
        case standard
        /// Indented child of the section above it.
        case sub
        /// `standard`, with the value in bold.
        case emphasizedValue
        /// Section subtotal.
        case total
        /// The one row a screen is about.
        case takeHome
    }

    let label: String
    let value: String
    var emphasis: Emphasis = .standard

    @Environment(\.dynamicTypeSize) private var typeSize
    private var stacked: Bool { typeSize >= .accessibility1 }

    var body: some View {
        layout
            .padding(.leading, emphasis == .sub ? 12 : 0)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var layout: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 2) {
                labelText
                valueText
            }
        } else {
            HStack(spacing: 8) {
                labelText
                Spacer(minLength: 8)
                valueText
            }
        }
    }

    private var labelText: some View {
        Text(label)
            .font(labelFont)
            .foregroundColor(labelColor)
    }

    private var valueText: some View {
        Text(value)
            .font(valueFont)
            .foregroundColor(valueColor)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .layoutPriority(1)
    }

    private var labelFont: Font {
        switch emphasis {
        case .standard, .sub, .emphasizedValue: .incSecondary
        case .total:          .incBody.weight(.bold)
        case .takeHome:       .incHeading.weight(.semibold)
        }
    }

    private var valueFont: Font {
        switch emphasis {
        case .standard:       .incSecondary
        case .sub:            .incSecondary
        case .emphasizedValue: .incSecondary.weight(.bold)
        case .total:          .incBody.weight(.bold)
        case .takeHome:       .incFigure
        }
    }

    private var labelColor: Color {
        switch emphasis {
        case .standard, .sub, .emphasizedValue: .incTextDim
        case .total, .takeHome: .incText
        }
    }

    private var valueColor: Color {
        switch emphasis {
        case .standard:        .incText
        case .sub:             .incTextDim
        case .emphasizedValue: .incText
        case .total:           .incText
        case .takeHome:        .incSageDeep
        }
    }

    private var verticalPadding: CGFloat {
        switch emphasis {
        case .standard, .total, .emphasizedValue: 4
        case .sub:              3
        case .takeHome:         0
        }
    }
}
