import Foundation

// Self-contained runnable check for ColorFormatting hex conversion and parsing.

@main
struct ColorFormattingCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    private static func approx(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < 0.01
    }

    static func main() {
        // 1. hexString formatting & clamping
        expect(ColorFormatting.hexString(red: 0.0, green: 0.0, blue: 0.0) == "#000000", "Black should be #000000")
        expect(ColorFormatting.hexString(red: 1.0, green: 1.0, blue: 1.0) == "#FFFFFF", "White should be #FFFFFF")
        expect(ColorFormatting.hexString(red: 0.0, green: 122.0 / 255.0, blue: 1.0) == "#007AFF",
               "Apple blue should format to #007AFF")
        expect(ColorFormatting.hexString(red: -0.5, green: 1.5, blue: Double.nan) == "#00FF00",
               "Out-of-range/NaN channels should clamp safely")

        // 2. parseHexColor validation
        if let parsed = ColorFormatting.parseHexColor("#3A82F6") {
            expect(approx(parsed.red, 0x3A / 255.0) && approx(parsed.green, 0x82 / 255.0) && approx(parsed.blue, 0xF6 / 255.0),
                   "Parsed RGB components should match #3A82F6")
        } else {
            expect(false, "Valid #3A82F6 should parse")
        }

        if let lower = ColorFormatting.parseHexColor("  #ff00aa\n") {
            expect(approx(lower.red, 1.0) && approx(lower.green, 0.0) && approx(lower.blue, 0xAA / 255.0),
                   "Lowercase and whitespace-padded hex should parse")
        } else {
            expect(false, "Trimmed lowercase #ff00aa should parse")
        }

        expect(ColorFormatting.parseHexColor("#FFF") == nil, "Short 3-digit hex should return nil")
        expect(ColorFormatting.parseHexColor("123456") == nil, "Missing # prefix should return nil")
        expect(ColorFormatting.parseHexColor("#GGGGGG") == nil, "Non-hex chars should return nil")
        expect(ColorFormatting.parseHexColor("hello world") == nil, "Plain text should return nil")

        print("ColorFormattingCheck: all assertions passed!")
    }
}
