import Foundation

/// Two spiders on one desktop: settings for the second one and territory disputes.
extension World {

    /// A fresh save for the second spider ("lodger"): its own name, colours and personality.
    public static func companionSave(from main: SaveData) -> SaveData {
        var s = SaveData(spider: SpiderRecord(name: ["Tessa", "Filo", "Nodo", "Trama", "Ordito", "Spola"].randomElement()!))
        s.settings = companionSettings(from: main.settings, look: SpiderLook())
        s.achievements = [:]
        return s
    }

    /// Main settings, minus what only the main spider owns (insects, notifications, sound, its look).
    public static func companionSettings(from main: AppSettings, look: SpiderLook) -> AppSettings {
        var s = main
        s.insectsEnabled = false
        s.notificationsEnabled = false
        s.soundEnabled = false
        s.look = look
        return s
    }

    /// How likely it is to win a stand-off: bold, big spiders win more often.
    public var disputeStrength: Double { personality.aggression * 0.6 + body.scale * 0.3 + (anger > 0.3 ? 0.15 : 0) }

    /// Whether it can be drawn into a stand-off right now.
    public var canDispute: Bool {
        body.isGrounded && game == nil && !isFocusing && !state.isCommitted && state != .sleeping && state != .escaping
    }

    /// Bond with the lodger, 0…1 (kept by the main spider).
    public var companionAffinity: Double { save.companionAffinity ?? 0 }

    public func adjustAffinity(_ d: Double) { save.companionAffinity = (companionAffinity + d).clamped(0, 1) }

    /// Courtship drumming: it faces the other spider and taps the silk with its front legs.
    public func courtship(partner: Vec2, partnerName: String) {
        enter(.idle)
        seqDuration = 6
        courtTimer = 5
        courtFace = partner
        show(.love, duration: 2.4, force: true)
        emit(.courtship(partnerName))
        save.appendHistory(HistoryEvent(date: perception.date, kind: .rare, detail: tr("Danza sui fili con \(partnerName)", "Danced on the threads with \(partnerName)")),
                           cap: config.maxHistoryEvents)
    }

    func courtCommand(dt: Double) -> MotorCommand? {
        guard courtTimer > 0 else { return nil }
        guard state == .idle else { courtTimer = 0; return nil }
        courtTimer -= dt
        var cmd = MotorCommand(faceTarget: courtFace)
        cmd.posture.frontRaise = 0.3 + 0.7 * abs(sin(simTime * 14))
        cmd.posture.alert = 0.4
        if let w = web, body.position.distance(to: w.hub) < w.radius, rng.chance(dt * 6) { w.pluck(at: body.position, strength: 0.6, radius: 40) }
        return cmd
    }

    /// Outcome of a territory dispute with the other spider standing at `rival`.
    public func territoryDispute(rival: Vec2, rivalName: String, won: Bool) {
        if won {
            anger = min(1, anger + 0.15)
            show(.angry, duration: 1.8, force: true)
            enter(.idle)
        } else {
            show(.scared, duration: 1.6, force: true)
            startle(source: rival, strength: 0.7)
        }
        save.appendHistory(HistoryEvent(date: perception.date, kind: .rare,
                                        detail: won ? tr("Ha difeso il suo territorio da \(rivalName)", "Defended its territory from \(rivalName)")
                                                    : tr("Ha ceduto il territorio a \(rivalName)", "Gave way to \(rivalName)")),
                           cap: config.maxHistoryEvents)
    }
}
