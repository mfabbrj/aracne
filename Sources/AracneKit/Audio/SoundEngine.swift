import AVFoundation
import SpiderCore

/// Discreet, fully synthesised sound effects (no audio files are bundled).
/// The engine runs only while sounds are enabled and stops after a period of silence.
final class SoundEngine {
    enum Effect: CaseIterable {
        case footstep, silk, capture, crunch, molt, poke, startle, chime, drop
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var nextPlayer = 0
    private var idleTimer: Timer?
    private var lastPlay: [Effect: TimeInterval] = [:]
    var enabled = false {
        didSet { if !enabled { shutdown() } }
    }
    var volume: Float = 0.35

    init() {
        for e in Effect.allCases { buffers[e] = synthesize(e) }
    }

    func play(_ e: Effect, gain: Float = 1) {
        guard enabled, let buffer = buffers[e] else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let minGap: TimeInterval = e == .footstep ? 0.12 : 0.05
        if let t = lastPlay[e], now - t < minGap { return }
        lastPlay[e] = now
        guard ensureRunning() else { return }
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        p.volume = volume * gain
        p.scheduleBuffer(buffer, at: nil, options: [.interrupts])
        if !p.isPlaying { p.play() }
        scheduleIdleStop()
    }

    private func ensureRunning() -> Bool {
        if players.isEmpty {
            for _ in 0..<6 {
                let p = AVAudioPlayerNode()
                engine.attach(p)
                engine.connect(p, to: engine.mainMixerNode, format: format)
                players.append(p)
            }
        }
        if !engine.isRunning {
            do { try engine.start() } catch {
                Log.audio.error("Audio engine failed: \(error.localizedDescription, privacy: .public)")
                return false
            }
        }
        return true
    }

    private func scheduleIdleStop() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in self?.shutdown() }
    }

    func shutdown() {
        idleTimer?.invalidate()
        idleTimer = nil
        players.forEach { $0.stop() }
        if engine.isRunning { engine.stop() }
    }

    // MARK: Synthesis

    private func synthesize(_ e: Effect) -> AVAudioPCMBuffer {
        let sr = 44_100.0
        let duration: Double
        switch e {
        case .footstep: duration = 0.025
        case .silk: duration = 0.22
        case .capture: duration = 0.12
        case .crunch: duration = 0.18
        case .molt: duration = 0.9
        case .poke: duration = 0.06
        case .startle: duration = 0.14
        case .chime: duration = 0.9
        case .drop: duration = 0.35
        }
        let n = AVAudioFrameCount(duration * sr)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        buf.frameLength = n
        let out = buf.floatChannelData![0]
        var rng = SeededRandom(seed: UInt64(e.hashValue & 0xFFFF) + 11)
        var lp = 0.0, hp = 0.0, prev = 0.0
        for i in 0..<Int(n) {
            let t = Double(i) / sr
            let u = t / duration
            let noise = rng.range(-1, 1)
            var v = 0.0
            switch e {
            case .footstep:
                // Tiny tick of chitin on a surface.
                lp += (noise - lp) * 0.35
                v = lp * exp(-t * 260) * 0.5
            case .silk:
                // Soft high "zip": band-passed noise with a rising sweep.
                lp += (noise - lp) * (0.15 + u * 0.4)
                hp = lp - prev; prev = lp
                v = hp * sin(.pi * u) * 0.9
            case .capture:
                lp += (noise - lp) * 0.5
                v = lp * exp(-t * 40) * 0.6 + sin(2 * .pi * 900 * t) * exp(-t * 60) * 0.15
            case .crunch:
                lp += (noise - lp) * 0.6
                let grains = sin(2 * .pi * 23 * t) > 0.3 ? 1.0 : 0.3
                v = lp * grains * exp(-t * 12) * 0.5
            case .molt:
                // Slow crackling as the old cuticle splits.
                lp += (noise - lp) * 0.25
                let crackle = rng.chance(0.004) ? rng.range(0.4, 1) : 0
                v = (lp * 0.08 + crackle * noise) * sin(.pi * u)
            case .poke:
                v = sin(2 * .pi * 420 * t) * exp(-t * 70) * 0.35
            case .startle:
                lp += (noise - lp) * 0.7
                v = lp * exp(-t * 25) * 0.55
            case .chime:
                // Two soft partials, like a small glass bell.
                v = (sin(2 * .pi * 1318.5 * t) * 0.6 + sin(2 * .pi * 1975.5 * t) * 0.3) * exp(-t * 4.5) * 0.25
            case .drop:
                lp += (noise - lp) * 0.08
                v = lp * sin(.pi * u) * 0.5 + sin(2 * .pi * (600 - 400 * u) * t) * 0.05 * (1 - u)
            }
            // Short fade in/out avoids clicks.
            let edge = min(1, min(Double(i), Double(Int(n) - i)) / 64)
            out[i] = Float(v * edge)
        }
        return buf
    }
}
