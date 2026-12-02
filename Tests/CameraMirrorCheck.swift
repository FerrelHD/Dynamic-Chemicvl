import Foundation

// Self-contained runnable check for CameraMirrorTokenGuard monotonic cancellation & thread safety.

@main
struct CameraMirrorCheck {
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), "FAIL: \(message)")
    }

    static func main() {
        let guardObj = CameraMirrorTokenGuard()

        // 1. Sequential start -> stop -> reopen invalidation
        let firstStart = guardObj.advance()
        expect(firstStart == 1 && guardObj.isCurrent(firstStart), "First token should be current")

        let stopToken = guardObj.advance()
        expect(stopToken == 2 && !guardObj.isCurrent(firstStart) && guardObj.isCurrent(stopToken),
               "Stop must invalidate in-flight start token")

        let secondStart = guardObj.advance()
        expect(secondStart == 3 && !guardObj.isCurrent(stopToken) && guardObj.isCurrent(secondStart),
               "Reopen must supersede prior stop/start tokens")

        // 2. Concurrent hammer under DispatchQueue.concurrentPerform
        let iterations = 200
        let queue = DispatchQueue(label: "com.notchflow.test.cameraguard", attributes: .concurrent)
        let group = DispatchGroup()
        for _ in 0..<iterations {
            group.enter()
            queue.async {
                let tok = guardObj.advance()
                _ = guardObj.isCurrent(tok)
                group.leave()
            }
        }
        group.wait()

        let finalToken = guardObj.advance()
        expect(finalToken == 3 + iterations + 1 && guardObj.isCurrent(finalToken),
               "Final token after concurrent advances should be exact (\(3 + iterations + 1)), got \(finalToken)")

        print("CameraMirrorCheck: all assertions passed!")
    }
}
