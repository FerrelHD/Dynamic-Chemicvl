import AppKit

// Self-contained runnable check for NSImage.extractDominantColor.

@main
struct DominantColorCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    private static func makeTestImage(color: NSColor, size: NSSize = NSSize(width: 32, height: 32)) -> NSImage {
        let img = NSImage(size: size)
        img.lockFocus()
        color.drawSwatch(in: NSRect(origin: .zero, size: size))
        img.unlockFocus()
        return img
    }

    static func main() {
        // 1. Test Monochrome / Billie Eilish aesthetic (R=0.39, G=0.38, B=0.38)
        let billieColor = NSColor(red: 0.39, green: 0.38, blue: 0.38, alpha: 1.0)
        let billieImg = makeTestImage(color: billieColor)
        guard let billieExtracted = billieImg.extractDominantColor() else {
            preconditionFailure("FAIL: Failed to extract color from monochrome image")
        }
        print("Billie extracted: hue=\(billieExtracted.hueComponent), sat=\(billieExtracted.saturationComponent), bri=\(billieExtracted.brightnessComponent)")
        expect(billieExtracted.saturationComponent <= 0.05,
               "Monochrome artwork must not have forced high saturation (got \(billieExtracted.saturationComponent))")

        // 2. Test Pure Vibrant Blue
        let blueColor = NSColor(red: 0.10, green: 0.50, blue: 0.95, alpha: 1.0)
        let blueImg = makeTestImage(color: blueColor)
        guard let blueExtracted = blueImg.extractDominantColor() else {
            preconditionFailure("FAIL: Failed to extract color from blue image")
        }
        print("Blue extracted: hue=\(blueExtracted.hueComponent), sat=\(blueExtracted.saturationComponent), bri=\(blueExtracted.brightnessComponent)")
        expect(blueExtracted.saturationComponent >= 0.50,
               "Vibrant blue artwork must retain high saturation (got \(blueExtracted.saturationComponent))")
        expect(blueExtracted.hueComponent >= 0.55 && blueExtracted.hueComponent <= 0.65,
               "Blue hue must be authentic (got \(blueExtracted.hueComponent))")

        // 3. Test Dark Moody Midnight Blue
        let darkNavy = NSColor(red: 0.05, green: 0.10, blue: 0.30, alpha: 1.0)
        let darkImg = makeTestImage(color: darkNavy)
        guard let darkExtracted = darkImg.extractDominantColor() else {
            preconditionFailure("FAIL: Failed to extract color from dark image")
        }
        print("Dark Navy extracted: hue=\(darkExtracted.hueComponent), sat=\(darkExtracted.saturationComponent), bri=\(darkExtracted.brightnessComponent)")
        expect(darkExtracted.brightnessComponent <= 0.35,
               "Dark moody artwork must not be clamped up to washed-out milky brightness (got \(darkExtracted.brightnessComponent))")

        print("✅ All dominant color tests passed successfully!")
    }
}
