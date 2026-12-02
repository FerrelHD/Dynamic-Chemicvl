import AppKit
import Foundation

public enum ColorFormatting {
    public static func hexString(red: Double, green: Double, blue: Double) -> String {
        let r = Int(round(max(0.0, min(1.0, red.isFinite ? red : 0.0)) * 255.0))
        let g = Int(round(max(0.0, min(1.0, green.isFinite ? green : 0.0)) * 255.0))
        let b = Int(round(max(0.0, min(1.0, blue.isFinite ? blue : 0.0)) * 255.0))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    public static func parseHexColor(_ string: String) -> (red: Double, green: Double, blue: Double)? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 7, trimmed.hasPrefix("#") else { return nil }
        let hexPart = trimmed.dropFirst()
        guard hexPart.allSatisfy({ $0.isHexDigit }),
              let value = UInt32(hexPart, radix: 16) else {
            return nil
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (r, g, b)
    }
}

public class ColorPickerService {
    public static let shared = ColorPickerService()

    private init() {}

    public func pickColor(completion: @escaping (_ hex: String, _ color: NSColor) -> Void) {
        DispatchQueue.main.async {
            let sampler = NSColorSampler()
            sampler.show { selectedColor in
                guard let picked = selectedColor else { return }
                let rgbColor = picked.usingColorSpace(.sRGB) ?? picked.usingColorSpace(.deviceRGB) ?? picked
                let hex = ColorFormatting.hexString(
                    red: Double(rgbColor.redComponent),
                    green: Double(rgbColor.greenComponent),
                    blue: Double(rgbColor.blueComponent)
                )
                DispatchQueue.main.async {
                    completion(hex, rgbColor)
                }
            }
        }
    }
}
