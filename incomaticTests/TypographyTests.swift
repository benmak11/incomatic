//
//  TypographyTests.swift
//  incomaticTests
//
//  Guards the type scale. A hardcoded font size ignores Dynamic Type, so every
//  remaining call is a legibility bug waiting to be migrated; the allowlist
//  below is the backlog, and it only ever shrinks.
//

import SwiftUI
import UIKit
import XCTest
@testable import Incomatic

@MainActor
final class TypographyTests: XCTestCase {

    // MARK: - The raw-size guard

    /// Files still holding raw sizes. One migration PR per folder deletes its
    /// own entries; a file that keeps an entry but no longer has a raw size
    /// fails too, so the list cannot rot.
    private static let allowlist: Set<String> = [
        // Permanent. A widget draws into a system-owned rectangle that does not
        // grow with Dynamic Type, so scaling text here overflows the box.
        "IncomaticWidget/PaydayWidget.swift",
        "incomatic/Account/AccountGlyph.swift",
        "incomatic/Account/AccountSheet.swift",
        "incomatic/Account/SaveBanner.swift",
        "incomatic/Account/SavedToast.swift",
        "incomatic/Budget/BudgetAddExpenseSheet.swift",
        "incomatic/Budget/BudgetConsentSheet.swift",
        "incomatic/Budget/BudgetGeneratingView.swift",
        "incomatic/Budget/BudgetGoalEditorSheet.swift",
        "incomatic/Budget/BudgetOutlookView.swift",
        "incomatic/Budget/BudgetShell.swift",
        "incomatic/Budget/BudgetVisuals.swift",
        "incomatic/Budget/ExpenseEditorView.swift",
        "incomatic/Budget/GoalProgressView.swift",
        "incomatic/Budget/GoalsEntryView.swift",
        "incomatic/Budget/InsightsBudgetCTACard.swift",
        "incomatic/Budget/PaycheckTimelineView.swift",
        "incomatic/Calculator/BenefitsSection.swift",
        "incomatic/Calculator/CalculatorBottomDock.swift",
        "incomatic/Calculator/CalculatorFields.swift",
        "incomatic/Calculator/EarningsSection.swift",
        // UIKit text field: migrates with the Calculator PR, via
        // UIFontMetrics(forTextStyle:).scaledFont(for:).
        "incomatic/Calculator/FormattedCurrencyField.swift",
        "incomatic/Calculator/StateSection.swift",
        "incomatic/Calculator/StickyProgressCTA.swift",
        "incomatic/Equity/EquityCardView.swift",
        "incomatic/Equity/GrantDetailView.swift",
        "incomatic/Equity/GrantFormView.swift",
        "incomatic/Equity/GrantsSheet.swift",
        "incomatic/Equity/VestTimelineView.swift",
        "incomatic/History/HistoryTab.swift",
        "incomatic/History/SessionDetailView.swift",
        "incomatic/History/SessionRow.swift",
        "incomatic/Insights/EarningsBreakdownView.swift",
        "incomatic/Insights/InsightsTab.swift",
        "incomatic/Insights/YearlyOutlookView.swift",
        "incomatic/LaunchView.swift",
        "incomatic/Navigation/AppNav.swift",
        "incomatic/Onboarding/OnboardingNotebookView.swift",
        "incomatic/Onboarding/OnboardingReviewView.swift",
        "incomatic/Payday/AnchorEditorView.swift",
        "incomatic/Payday/PaydayAnchorRevealView.swift",
        "incomatic/Payday/PaydayCountdownView.swift",
        "incomatic/Payday/PaydayPromptViews.swift",
        "incomatic/UpgradeRequiredView.swift",
    ]

    /// Source with whitespace removed, plus the 1-based source line each
    /// surviving character came from. Collapsing whitespace is what lets the
    /// guard see `.system(size : 13)` and a call wrapped over two lines.
    private struct FlatSource {
        let chars: [Character]
        let lineOf: [Int]
    }

    /// `skipping` is matched against the raw line, so a trailing `// glyph`
    /// still counts. `codeSkipping` is matched after the comment is stripped:
    /// prose naming an exempt API must not exempt a literal beside it.
    private static func flatten(_ source: String,
                                skipping: [String],
                                codeSkipping: [String] = []) -> FlatSource {
        var chars: [Character] = []
        var lineOf: [Int] = []
        for (idx, line) in source.components(separatedBy: .newlines).enumerated() {
            guard !skipping.contains(where: line.contains) else { continue }
            let code = line.components(separatedBy: "//").first ?? line
            guard !codeSkipping.contains(where: code.contains) else { continue }
            for ch in code where !ch.isWhitespace {
                chars.append(ch)
                lineOf.append(idx + 1)
            }
        }
        return FlatSource(chars: chars, lineOf: lineOf)
    }

    /// Flat indices where `marker` starts.
    private static func occurrences(of marker: String, in flat: FlatSource) -> [Int] {
        let needle = Array(marker)
        guard flat.chars.count >= needle.count else { return [] }
        return (0...(flat.chars.count - needle.count))
            .filter { Array(flat.chars[$0..<($0 + needle.count)]) == needle }
    }

    /// True when the size argument starting at `start` contains a digit, i.e.
    /// it is hardcoded rather than a `@ScaledMetric` value fed in by
    /// `incScaledFont`. A ternary of two literals counts as hardcoded.
    private static func sizeIsHardcoded(from start: Int, in flat: FlatSource) -> Bool {
        var depth = 0
        for i in start..<flat.chars.count {
            let ch = flat.chars[i]
            if ch == "(" {
                depth += 1
            } else if ch == ")" {
                if depth == 0 { return false }
                depth -= 1
            } else if depth == 0 {
                if ch == "," { return false }
                if ch.isNumber { return true }
            }
        }
        return false
    }

    /// 1-based line numbers holding a hardcoded font size, SwiftUI or UIKit.
    ///
    /// A trailing `// glyph` exempts the line: an SF Symbol is sized in points
    /// on purpose, and `Image` is not reliably greppable from the font call.
    /// A real `UIFontMetrics` call also exempts it, since that scales a literal
    /// on purpose. Naming it in a comment does not.
    static func rawSizeLines(in source: String) -> [Int] {
        let flat = flatten(source, skipping: ["// glyph"], codeSkipping: ["scaledFont(for:"])
        var hits: Set<Int> = []
        for marker in [".system(size:", "systemFont(ofSize:"] {
            for start in occurrences(of: marker, in: flat)
            where sizeIsHardcoded(from: start + marker.count, in: flat) {
                hits.insert(flat.lineOf[start])
            }
        }
        return hits.sorted()
    }

    /// 1-based line numbers applying `incLabel` as a bare font, which drops the
    /// tracking `incLabelStyle()` carries.
    static func bareLabelFontLines(in source: String) -> [Int] {
        let flat = flatten(source, skipping: [])
        return occurrences(of: ".font(.incLabel)", in: flat).map { flat.lineOf[$0] }
    }

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // incomaticTests
            .deletingLastPathComponent()   // repo root
    }

    private func sourceFiles() throws -> [String] {
        var found: [String] = []
        for folder in ["incomatic", "IncomaticWidget"] {
            let base = repoRoot.appendingPathComponent(folder)
            let walker = try XCTUnwrap(FileManager.default.enumerator(atPath: base.path),
                                       "source folder \(folder) not found at \(base.path)")
            for case let name as String in walker where name.hasSuffix(".swift") {
                found.append("\(folder)/\(name)")
            }
        }
        return found.sorted()
    }

    func test_rawFontSizesOnlyAppearInAllowlistedFiles() throws {
        let files = try sourceFiles()
        XCTAssertGreaterThan(files.count, 40, "source walk found almost nothing - wrong root?")

        var offenders: [String] = []
        var stale: [String] = []
        for path in files {
            let source = try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
            let lines = Self.rawSizeLines(in: source)
            if lines.isEmpty {
                if Self.allowlist.contains(path) { stale.append(path) }
            } else if !Self.allowlist.contains(path) {
                offenders.append("\(path):\(lines.map(String.init).joined(separator: ","))")
            }
        }

        XCTAssertEqual(offenders, [], "hardcoded font size outside the allowlist - use a Typography token")
        XCTAssertEqual(stale, [], "allowlisted file has no raw sizes left - delete its entry")
    }

    /// The stale check only sees files the walk visits, so a renamed or deleted
    /// file would leave its entry behind forever.
    func test_everyAllowlistEntryIsAFileTheWalkFinds() throws {
        let files = Set(try sourceFiles())
        let missing = Self.allowlist.subtracting(files).sorted()
        XCTAssertEqual(missing, [], "allowlisted path does not exist - delete or rename its entry")
    }

    func test_noSourceAppliesTheLabelTokenAsABareFont() throws {
        var offenders: [String] = []
        for path in try sourceFiles() {
            let source = try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
            let lines = Self.bareLabelFontLines(in: source)
            if !lines.isEmpty {
                offenders.append("\(path):\(lines.map(String.init).joined(separator: ","))")
            }
        }
        XCTAssertEqual(offenders, [], ".font(.incLabel) drops the tracking - use .incLabelStyle()")
    }

    func test_theGuardExemptsGlyphLinesAndNothingElse() {
        let source = """
        Image(systemName: "star")
            .font(.system(size: 13, weight: .bold)) // glyph
        Text("hi")
            .font(.system(size: 13, weight: .bold))
        """
        XCTAssertEqual(TypographyTests.rawSizeLines(in: source), [4])
    }

    func test_theGuardSeesThroughWhitespaceAndLineBreaks() {
        let spaced = #"Text("hi").font(.system(size : 13, weight: .bold))"#
        XCTAssertEqual(TypographyTests.rawSizeLines(in: spaced), [1])

        let wrapped = """
        Text("hi")
            .font(.system(
                size: 13,
                weight: .bold))
        """
        XCTAssertEqual(TypographyTests.rawSizeLines(in: wrapped), [2])
    }

    func test_theGuardCatchesUIKitSystemFontButNotAMetricsScaledOne() {
        let raw = "field.font = .systemFont(ofSize: 22, weight: .semibold)"
        XCTAssertEqual(TypographyTests.rawSizeLines(in: raw), [1])

        let scaled = "field.font = metrics.scaledFont(for: .systemFont(ofSize: 22, weight: .semibold))"
        XCTAssertEqual(TypographyTests.rawSizeLines(in: scaled), [])
    }

    func test_namingTheMetricsWrapperInACommentDoesNotExemptTheLine() {
        let sameLine = "field.font = .systemFont(ofSize: 22)  // not scaledFont(for:) yet"
        XCTAssertEqual(TypographyTests.rawSizeLines(in: sameLine), [1],
                       "a comment naming the exempt API smuggled a literal past the guard")

        let docThenCode = """
        /// Migrate via UIFontMetrics.scaledFont(for:).
        field.font = .systemFont(ofSize: 16)
        """
        XCTAssertEqual(TypographyTests.rawSizeLines(in: docThenCode), [2])
    }

    func test_theGuardAllowsASizeThatIsNotALiteral() {
        let scaled = """
        @ScaledMetric(relativeTo: .largeTitle) private var hero: CGFloat = 46
        Text("hi").font(.system(size: hero, weight: .medium))
        """
        XCTAssertEqual(TypographyTests.rawSizeLines(in: scaled), [])
    }

    func test_theBareLabelFontCheckFindsItAndIgnoresTheStyleHelper() {
        XCTAssertEqual(TypographyTests.bareLabelFontLines(in: #"Text("x").font(.incLabel)"#), [1])
        XCTAssertEqual(TypographyTests.bareLabelFontLines(in: #"Text("x").incLabelStyle()"#), [])
    }

    // MARK: - Legibility floor

    func test_everyTokenIsAtLeastElevenPointAtDefaultSize() {
        let traits = UITraitCollection(preferredContentSizeCategory: .large)
        for (token, style) in IncTypeScale.styles {
            let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits).pointSize
            XCTAssertGreaterThanOrEqual(size, 11, "\(token) resolves to \(size)pt, below the legibility floor")
        }
    }

    // MARK: - Ink probing

    /// One run of consecutive raster rows that carry ink.
    private struct InkBand {
        let minX: Int
        let maxX: Int
        let top: Int
        let bottom: Int
    }

    /// Renders on white and returns the ink as vertical bands, top to bottom.
    /// Ink left of `xFrom` is ignored, which isolates the trailing column a
    /// right-aligned value draws in. Host the view directly: ImageRenderer
    /// draws a ScrollView as empty.
    private func inkBands<V: View>(_ view: V, width: CGFloat, xFrom: Int = 0) throws -> [InkBand] {
        let renderer = ImageRenderer(content: view
            .frame(width: width)
            .background(Color.white))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.uiImage, "view did not render")
        let cg = try XCTUnwrap(image.cgImage)
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(
            data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        var bands: [InkBand] = []
        var open: (minX: Int, maxX: Int, top: Int, bottom: Int)?
        for y in 0..<h {
            var minX = w, maxX = -1
            for x in xFrom..<w {
                let i = (y * w + x) * 4
                if !(px[i] == 255 && px[i + 1] == 255 && px[i + 2] == 255) {
                    minX = min(minX, x); maxX = max(maxX, x)
                }
            }
            if maxX < 0 {
                if let band = open {
                    bands.append(InkBand(minX: band.minX, maxX: band.maxX, top: band.top, bottom: band.bottom))
                    open = nil
                }
            } else if let band = open {
                open = (min(band.minX, minX), max(band.maxX, maxX), band.top, y)
            } else {
                open = (minX, maxX, y, y)
            }
        }
        if let band = open {
            bands.append(InkBand(minX: band.minX, maxX: band.maxX, top: band.top, bottom: band.bottom))
        }
        return bands
    }

    private func inkBounds<V: View>(_ view: V, width: CGFloat) throws -> (minX: Int, maxX: Int, height: Int) {
        let bands = try inkBands(view, width: width)
        guard let first = bands.first, let last = bands.last else { return (-1, -1, 0) }
        return (bands.map(\.minX).min() ?? -1,
                bands.map(\.maxX).max() ?? -1,
                last.bottom - first.top + 1)
    }

    // MARK: - IncValueRow reflow

    private static let rowWidth: CGFloat = 390
    /// iPhone SE inside an IncCard: 375 - 32 outer - 40 card padding.
    private static let tightRowWidth: CGFloat = 303

    func test_theRowSitsLabelLeftValueRightAtDefaultSize() throws {
        let bounds = try inkBounds(
            IncValueRow(label: "Take home", value: "$1,234")
                .environment(\.dynamicTypeSize, .large),
            width: Self.rowWidth)
        // maxX stays -1 on a blank render, which would satisfy the bound below.
        XCTAssertGreaterThanOrEqual(bounds.maxX, 0, "nothing drew at all")
        XCTAssertGreaterThan(bounds.maxX, Int(Self.rowWidth) - 24,
                             "value is not pinned to the trailing edge - the row is not horizontal")
    }

    func test_theRowStacksAtAccessibilitySizes() throws {
        let row = IncValueRow(label: "Take home", value: "$1,234")
        let stacked = try inkBands(row.environment(\.dynamicTypeSize, .accessibility3),
                                   width: Self.rowWidth)
        XCTAssertFalse(stacked.isEmpty, "nothing drew at all")
        XCTAssertLessThan(stacked.map(\.maxX).max() ?? Int(Self.rowWidth), Int(Self.rowWidth) - 24,
                          "ink still reaches the trailing edge - the row did not reflow")
        // A label-only render also satisfies the bound above, so require the
        // value's own band: the stack is two lines, not one.
        XCTAssertGreaterThanOrEqual(stacked.count, 2,
                                    "stacked row drew one band - the value is missing")
    }

    func test_theValueStaysOnOneLineWhenTheLabelIsLong() throws {
        // 201pt label + 8pt gap + 111pt value needs 320pt in 303pt: something
        // has to give, and it must not be the number. The label wraps on the
        // left, so ink past x=150 is the value and nothing else.
        let value = try inkBands(
            IncValueRow(label: "Additional Medicare Tax", value: "-$12,345.67")
                .environment(\.dynamicTypeSize, .xxxLarge),
            width: Self.tightRowWidth, xFrom: 150)
        XCTAssertEqual(value.count, 1, "the value drew on \(value.count) lines, not one")
        let band = try XCTUnwrap(value.first)
        XCTAssertGreaterThan(band.maxX, Int(Self.tightRowWidth) - 12, "the value is not at the trailing edge")
        XCTAssertGreaterThan(band.maxX - band.minX, 100, "only part of the number drew - it wrapped")
    }

    func test_theValueNeverWrapsWhenTheRowIsTooNarrow() throws {
        // An empty label isolates the number: every pixel of ink is the value,
        // and a row this narrow cannot hold it without shrinking or truncating.
        let row = IncValueRow(label: "", value: "-$12,345.67")
        let roomy = try inkBounds(row.environment(\.dynamicTypeSize, .xxxLarge), width: Self.tightRowWidth)
        let cramped = try inkBounds(row.environment(\.dynamicTypeSize, .xxxLarge), width: 110)
        XCTAssertGreaterThan(roomy.height, 0, "nothing drew at all")
        XCTAssertGreaterThan(cramped.maxX, 0, "nothing drew in the narrow row")
        XCTAssertLessThanOrEqual(cramped.height, roomy.height,
                                 "the number wrapped: \(cramped.height)px of ink where one line is \(roomy.height)px")
    }

    func test_everyEmphasisDrawsBothHalves() throws {
        let cases: [(String, IncValueRow.Emphasis)] = [
            ("standard", .standard), ("sub", .sub), ("emphasizedValue", .emphasizedValue),
            ("total", .total), ("takeHome", .takeHome),
        ]
        for (name, emphasis) in cases {
            let bounds = try inkBounds(
                IncValueRow(label: "Federal tax", value: "$1,234", emphasis: emphasis)
                    .environment(\.dynamicTypeSize, .large),
                width: Self.rowWidth)
            XCTAssertGreaterThan(bounds.maxX, Int(Self.rowWidth) - 24, "\(name): no value at the trailing edge")
            XCTAssertLessThanOrEqual(bounds.minX, 16, "\(name): no label at the leading edge")
        }
    }

    // MARK: - The scaled-size escape hatch

    func test_theScaledFontHelperGrowsWithDynamicType() throws {
        let hero = Text("$1,234").incScaledFont(46, relativeTo: .largeTitle, weight: .medium)
        let small = try inkBounds(hero.environment(\.dynamicTypeSize, .large), width: Self.rowWidth)
        let large = try inkBounds(hero.environment(\.dynamicTypeSize, .accessibility3), width: Self.rowWidth)
        XCTAssertGreaterThan(large.height, small.height, "incScaledFont did not scale")
    }

    func test_maxTypeSizeStopsTheGrowth() throws {
        let capped = Text("$1,234")
            .incScaledFont(46, relativeTo: .largeTitle, weight: .medium)
            .incMaxTypeSize(.large)
        let small = try inkBounds(capped.environment(\.dynamicTypeSize, .large), width: Self.rowWidth)
        let large = try inkBounds(capped.environment(\.dynamicTypeSize, .accessibility3), width: Self.rowWidth)
        XCTAssertEqual(large.height, small.height, "incMaxTypeSize did not cap the growth")
    }

}
