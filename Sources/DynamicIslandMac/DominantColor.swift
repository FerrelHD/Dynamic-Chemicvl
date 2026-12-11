import AppKit

// MARK: - Native Artwork Dominant Color Extraction (CoreGraphics / Quantized Color Bucketing)
extension NSImage {
    public func extractDominantColor() -> NSColor? {
        var proposed = CGRect(origin: .zero, size: self.size)
        guard let cgImage = self.cgImage(forProposedRect: &proposed, context: nil, hints: nil)
                ?? self.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        
        let width = 32
        let height = 32
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var rawData = [UInt8](repeating: 0, count: width * height * 4)
        
        guard let context = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return nil }
        
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        struct HueBucket {
            var count: Int = 0
            var totalR: CGFloat = 0
            var totalG: CGFloat = 0
            var totalB: CGFloat = 0
            var totalSat: CGFloat = 0
            var totalBri: CGFloat = 0
        }
        
        let numBins = 24
        var buckets = [HueBucket](repeating: HueBucket(), count: numBins)
        var fallbackR: CGFloat = 0
        var fallbackG: CGFloat = 0
        var fallbackB: CGFloat = 0
        var totalSamples: CGFloat = 0
        
        for i in 0..<(width * height) {
            let offset = i * 4
            let a = CGFloat(rawData[offset + 3]) / 255.0
            guard a > 0.5 else { continue }
            
            let r = CGFloat(rawData[offset]) / 255.0
            let g = CGFloat(rawData[offset + 1]) / 255.0
            let b = CGFloat(rawData[offset + 2]) / 255.0
            
            fallbackR += r
            fallbackG += g
            fallbackB += b
            totalSamples += 1
            
            let color = NSColor(red: r, green: g, blue: b, alpha: 1.0)
            let sat = color.saturationComponent
            let bri = color.brightnessComponent
            
            // Filter extreme black noise (< 0.08) and pure washed-out white (< 0.08 sat at > 0.94 bri)
            if bri < 0.08 || (sat < 0.08 && bri > 0.94) { continue }
            
            // Only bucket pixels that possess authentic chromatic hue (saturation >= 0.12)
            // Neutral / monochrome pixels contribute to fallback average but must not pollute hue bins with false tints
            guard sat >= 0.12 else { continue }
            
            let hue = color.hueComponent
            let bin = min(numBins - 1, max(0, Int(hue * CGFloat(numBins))))
            buckets[bin].count += 1
            buckets[bin].totalR += r
            buckets[bin].totalG += g
            buckets[bin].totalB += b
            buckets[bin].totalSat += sat
            buckets[bin].totalBri += bri
        }
        
        var bestBucket: HueBucket?
        var bestScore: Double = -1
        
        for b in buckets {
            guard b.count > 0 else { continue }
            let countF = Double(b.count)
            let avgSat = Double(b.totalSat) / countF
            let avgBri = Double(b.totalBri) / countF
            
            // Frequency-weighted score with natural saturation & brightness boost
            let score = countF * (1.0 + sqrt(avgSat) * 1.5) * (0.6 + avgBri * 0.4)
            if score > bestScore {
                bestScore = score
                bestBucket = b
            }
        }
        
        if let winner = bestBucket, winner.count > 0 {
            let avgR = winner.totalR / CGFloat(winner.count)
            let avgG = winner.totalG / CGFloat(winner.count)
            let avgB = winner.totalB / CGFloat(winner.count)
            let rawColor = NSColor(red: avgR, green: avgG, blue: avgB, alpha: 1.0)
            
            // Calibrate for OLED Jet-Black MacBook Notch: keep authentic hue, allow natural brightness & saturation
            let h = rawColor.hueComponent
            let rawSat = rawColor.saturationComponent
            let s: CGFloat
            if rawSat < 0.06 {
                s = 0.0
            } else if rawSat < 0.18 {
                s = rawSat
            } else {
                s = min(0.85, max(0.22, rawSat * 1.05))
            }
            let br = min(0.65, max(0.22, rawColor.brightnessComponent))
            return NSColor(hue: h, saturation: s, brightness: br, alpha: 1.0)
        }
        
        if totalSamples > 0 {
            let fallbackColor = NSColor(
                red: fallbackR / totalSamples,
                green: fallbackG / totalSamples,
                blue: fallbackB / totalSamples,
                alpha: 1.0
            )
            let rawSat = fallbackColor.saturationComponent
            let s: CGFloat
            if rawSat < 0.06 {
                s = 0.0
            } else if rawSat < 0.18 {
                s = rawSat
            } else {
                s = min(0.85, max(0.22, rawSat * 1.05))
            }
            let br = min(0.65, max(0.22, fallbackColor.brightnessComponent))
            return NSColor(hue: fallbackColor.hueComponent, saturation: s, brightness: br, alpha: 1.0)
        }
        
        return nil
    }
}
