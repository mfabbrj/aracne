import AppKit
import QuartzCore
import SpiderCore

/// Display-synchronised tick with an adjustable frame rate. Paused entirely when nothing
/// is visible so the app costs no CPU or GPU while hidden.
final class FrameScheduler: NSObject {
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private(set) var targetFPS: Int = 30
    private(set) var isRunning = false
    var onFrame: ((Double) -> Void)?

    func start() {
        guard !isRunning else { return }
        isRunning = true
        lastTimestamp = 0
        if link == nil {
            let screen = NSScreen.main ?? NSScreen.screens.first
            guard let l = screen?.displayLink(target: self, selector: #selector(tick(_:))) else {
                Log.render.error("No display link available")
                return
            }
            l.add(to: .main, forMode: .common)
            link = l
        }
        applyRate()
        link?.isPaused = false
    }

    func stop() {
        isRunning = false
        link?.isPaused = true
    }

    /// Rebinds to the current main display (after display reconfiguration).
    func rebind() {
        let wasRunning = isRunning
        link?.invalidate()
        link = nil
        isRunning = false
        if wasRunning { start() }
    }

    func invalidate() {
        link?.invalidate()
        link = nil
        isRunning = false
    }

    func setTargetFPS(_ fps: Int) {
        guard fps != targetFPS else { return }
        targetFPS = fps
        applyRate()
    }

    private func applyRate() {
        let f = Float(targetFPS)
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: max(f * 0.5, 4), maximum: f, preferred: f)
    }

    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp
        let dt = lastTimestamp == 0 ? 1.0 / Double(targetFPS) : now - lastTimestamp
        lastTimestamp = now
        onFrame?(dt)
    }
}
