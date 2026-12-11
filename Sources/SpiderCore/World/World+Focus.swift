import Foundation

/// Focus mode: the spider goes to sleep in its den and stays still; no insects, sounds or notifications.
extension World {

    public var focusUntil: Date? { save.focusUntil }

    public var isFocusing: Bool {
        guard let u = save.focusUntil else { return false }
        return perception.date < u
    }

    public func startFocus(until end: Date) {
        if game != nil { endGame() }
        if carriedInsect != nil { _ = releaseCarried(at: body.position, velocity: .zero) }
        save.focusUntil = end
        for i in insects.indices {
            switch insects[i].phase {
            case .flying, .landed: insects[i].phase = .leaving
            default: break
            }
        }
        goToSleepForFocus()
        emit(.focusChanged(true))
    }

    public func endFocus() {
        guard save.focusUntil != nil else { return }
        save.focusUntil = nil
        if state == .sleeping { enter(.idle) }
        show(.curious, duration: 1.8, force: true)
        emit(.focusChanged(false))
    }

    func updateFocus() {
        guard let end = save.focusUntil else { return }
        if perception.date >= end { endFocus(); return }
        if state != .sleeping && !state.isCommitted && state != .held && state != .falling { goToSleepForFocus() }
    }

    private func goToSleepForFocus() {
        guard ![.held, .falling].contains(state) else { return }
        enter(.sleeping)
        seqDuration = .greatestFiniteMagnitude
    }
}
