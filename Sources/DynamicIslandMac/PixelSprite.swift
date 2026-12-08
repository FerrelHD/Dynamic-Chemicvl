import Foundation

// MARK: - Pixel Spark Sprite (pure, Foundation-only so Tests/PixelSpriteCheck.swift can compile it alone)
// 13x13 orange spark: rounded body + 8 rays, with a "twinkle" that walks around the rays.
public enum PixelSprite {
    public static let grid = 13

    public enum Ink: Equatable { case body, eye, zzz }

    public struct Pixel: Hashable {
        public let x: Int, y: Int
        public let ink: Ink
        // Identity is the cell, so a Set keeps one ink per cell.
        public static func == (a: Pixel, b: Pixel) -> Bool { a.x == b.x && a.y == b.y }
        public func hash(into h: inout Hasher) { h.combine(x); h.combine(y) }
    }

    public struct Pose {
        public var frame: Int = 0          // ticks at ~8 fps
        public var lookX: Int = 0          // -1, 0, 1
        public var lookY: Int = 0          // -1, 0, 1
        public var leftOpen = true
        public var rightOpen = true
        public var happy = false
        public var sleeping = false
        public var waving = false
        public init() {}
    }

    // Ray directions clockwise from top: base length (twinkle adds 1).
    private static let rays: [(dx: Int, dy: Int, base: Int)] = [
        (0, -1, 2), (1, -1, 2), (1, 0, 2), (1, 1, 2),
        (0, 1, 2), (-1, 1, 2), (-1, 0, 2), (-1, -1, 2),
    ]

    public static func pixels(_ p: Pose) -> [Pixel] {
        var out: [Pixel] = []
        let c = grid / 2
        // Happy / waving hop: one pixel up on odd frames.
        let hop = (p.happy || p.waving) && p.frame % 2 == 1 ? -1 : 0

        // Body: 7x7 with cut corners.
        for y in (c - 3)...(c + 3) {
            for x in (c - 3)...(c + 3) where !(abs(x - c) == 3 && abs(y - c) == 3) {
                out.append(Pixel(x: x, y: y + hop, ink: .body))
            }
        }

        // Rays: the twinkle walks one ray per 3 frames (every frame while waving). Sleeping = no twinkle.
        let lit = p.sleeping ? -1 : (p.waving ? p.frame : p.frame / 3) % rays.count
        for (i, r) in rays.enumerated() {
            let len = r.base + (i == lit ? 1 : 0)
            let start = r.dx != 0 && r.dy != 0 ? 3 : 4 // diagonals grow out of the cut corner
            for k in 0..<len {
                out.append(Pixel(x: c + r.dx * (start + k), y: c + r.dy * (start + k) + hop, ink: .body))
            }
        }

        // Eyes (cols c-2 and c+2, two pixels tall), carved into the body.
        let ex = p.sleeping ? 0 : p.lookX, ey = p.sleeping ? 0 : p.lookY
        for (dx, open) in [(-2, p.leftOpen), (2, p.rightOpen)] {
            let x = c + dx + ex, y = c - 1 + ey + hop
            if p.sleeping || p.happy {
                out.append(Pixel(x: x, y: p.happy ? y : y + 1, ink: .eye))           // flat line / squint
            } else if open {
                out.append(Pixel(x: x, y: y, ink: .eye))
                out.append(Pixel(x: x, y: y + 1, ink: .eye))
            } else {
                out.append(Pixel(x: x, y: y + 1, ink: .eye))                          // blink = 1px
            }
        }
        if p.happy { // little mouth
            for dx in -1...1 { out.append(Pixel(x: c + dx, y: c + 2 + hop, ink: .eye)) }
        }

        // Sleeping "z": one pixel drifting up the top-right corner, 4 steps.
        if p.sleeping {
            let s = p.frame / 4 % 4
            out.append(Pixel(x: grid - 2 + s % 2, y: 3 - s, ink: .zzz))
        }

        // Later pixels win (eyes over body): keep last occurrence per cell, drop off-grid.
        var seen = Set<Pixel>()
        return out.reversed().filter { (0..<grid).contains($0.x) && (0..<grid).contains($0.y) && seen.insert($0).inserted }
    }
}
