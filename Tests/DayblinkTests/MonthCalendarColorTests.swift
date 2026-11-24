import AppKit
import Testing
@testable import Dayblink

/// Weekend numbers must be easy to read on the panel glass (WCAG AA: 4.5:1 for small text).
struct MonthCalendarColorTests {
    /// Panel background behind the weekend columns, measured in a user screenshot (light mode on a dark desktop).
    static let lightGlass = (r: 173.0, g: 169.0, b: 175.0)
    /// Typical dark-mode panel background.
    static let darkGlass = (r: 40.0, g: 40.0, b: 43.0)

    @Test func weekendNumbersReadableInLightMode() {
        let ratio = contrast(MonthCalendarView.weekendNSColor, appearance: .aqua, on: Self.lightGlass)
        #expect(ratio >= 4.5, "contrast \(ratio)")
    }

    @Test func weekendNumbersReadableInDarkMode() {
        let ratio = contrast(MonthCalendarView.weekendNSColor, appearance: .darkAqua, on: Self.darkGlass)
        #expect(ratio >= 4.5, "contrast \(ratio)")
    }

    private func contrast(_ color: NSColor, appearance: NSAppearance.Name, on bg: (r: Double, g: Double, b: Double)) -> Double {
        var resolved: NSColor?
        NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
            resolved = color.usingColorSpace(.sRGB)
        }
        let c = resolved!
        let a = Double(c.alphaComponent)
        // The text is drawn over the background: blend the colors when the text is not opaque.
        let fg = (
            r: Double(c.redComponent) * 255 * a + bg.r * (1 - a),
            g: Double(c.greenComponent) * 255 * a + bg.g * (1 - a),
            b: Double(c.blueComponent) * 255 * a + bg.b * (1 - a)
        )
        let l1 = luminance(fg), l2 = luminance(bg)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    private func luminance(_ c: (r: Double, g: Double, b: Double)) -> Double {
        func lin(_ v: Double) -> Double {
            let s = v / 255
            return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }
}
