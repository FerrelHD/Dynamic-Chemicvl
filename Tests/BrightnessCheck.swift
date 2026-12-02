import Foundation

// Self-contained runnable check for BrightnessHelper percentage rounding and media key decoding.

@main
struct BrightnessCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    static func main() {
        // 1. Percentage normalization & clamping
        expect(BrightnessHelper.percent(from: 0.0) == 0, "0.0 should map to 0%")
        expect(BrightnessHelper.percent(from: 0.5) == 50, "0.5 should map to 50%")
        expect(BrightnessHelper.percent(from: 1.0) == 100, "1.0 should map to 100%")
        expect(BrightnessHelper.percent(from: -0.2) == 0, "Negative should clamp to 0%")
        expect(BrightnessHelper.percent(from: 1.4) == 100, "Above 1.0 should clamp to 100%")
        expect(BrightnessHelper.percent(from: Float.nan) == 0, "NaN should safely return 0%")

        // 2. System-defined aux media key decoding (subtype == 8, keyDown == 0x0A)
        let keyDownMask = 0x0A << 8
        let keyUpMask = 0x0B << 8

        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (2 << 16) | keyDownMask) == .display,
               "KeyCode 2 keyDown should classify as display brightness")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (3 << 16) | keyDownMask) == .display,
               "KeyCode 3 keyDown should classify as display brightness")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (21 << 16) | keyDownMask) == .keyboard,
               "KeyCode 21 keyDown should classify as keyboard backlight")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (22 << 16) | keyDownMask) == .keyboard,
               "KeyCode 22 keyDown should classify as keyboard backlight")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (23 << 16) | keyDownMask) == .keyboard,
               "KeyCode 23 keyDown should classify as keyboard backlight toggle")

        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (2 << 16) | keyUpMask) == nil,
               "KeyUp events should be ignored")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (2 << 16) | keyDownMask | 0x01) == .display,
               "Repeat keyDown display brightness event should still classify")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (21 << 16) | keyDownMask | 0x01) == .keyboard,
               "Repeat keyDown keyboard backlight event should still classify")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (2 << 16) | keyUpMask | 0x01) == nil,
               "KeyUp with repeat/modifier flags should remain ignored")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 7, data1: (2 << 16) | keyDownMask) == nil,
               "Non-aux subtype should be ignored")
        expect(BrightnessHelper.classifySystemDefinedKey(subtype: 8, data1: (0 << 16) | keyDownMask) == nil,
               "Volume keyCode 0 should not classify as brightness")

        print("BrightnessCheck: all assertions passed!")
    }
}
