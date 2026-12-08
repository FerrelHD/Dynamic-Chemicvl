import Foundation

// Self-contained runnable check for PixelSprite.
// swiftc Sources/DynamicIslandMac/PixelSprite.swift Tests/PixelSpriteCheck.swift -o /tmp/psc && /tmp/psc

@main
struct PixelSpriteCheck {
    private static func expect(_ c: @autoclosure () -> Bool, _ m: String) { precondition(c(), "FAIL: \(m)") }

    static func render(_ p: PixelSprite.Pose) -> [String] {
        var g = Array(repeating: Array(repeating: Character("."), count: PixelSprite.grid), count: PixelSprite.grid)
        for px in PixelSprite.pixels(p) { g[px.y][px.x] = px.ink == .body ? "#" : (px.ink == .eye ? "o" : "z") }
        return g.map { String($0) }
    }

    static func eyes(_ p: PixelSprite.Pose) -> Int { PixelSprite.pixels(p).filter { $0.ink == .eye }.count }

    static func main() {
        let idle = PixelSprite.Pose()
        let px = PixelSprite.pixels(idle)
        expect(Set(px).count == px.count, "one pixel per cell")
        expect(px.allSatisfy { (0..<13).contains($0.x) && (0..<13).contains($0.y) }, "all on grid")
        expect(eyes(idle) == 4, "open eyes are 2px each")

        var blink = idle; blink.leftOpen = false; blink.rightOpen = false
        expect(eyes(blink) == 2, "blink shrinks eyes to 1px")

        let t0 = idle; var t1 = idle; t1.frame = 3
        expect(render(t0) != render(t1), "twinkle moves between frames")

        var happy = idle; happy.happy = true; happy.frame = 1
        let eyeY = { (p: PixelSprite.Pose) in PixelSprite.pixels(p).filter { $0.ink == .eye }.map(\.y).min()! }
        var happy0 = happy; happy0.frame = 0
        expect(eyeY(happy) == eyeY(happy0) - 1, "happy hops up on odd frames")

        var sleep = idle; sleep.sleeping = true; sleep.lookX = 1
        expect(PixelSprite.pixels(sleep).contains { $0.ink == .zzz }, "sleep shows z")
        expect(eyes(sleep) == 2, "sleep eyes are flat lines")

        render(idle).forEach { print($0) }
        print("PixelSpriteCheck OK")
    }
}
