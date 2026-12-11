import Foundation

/// Direct user interactions (mouse on spider and web).
extension World {

    /// Precise-enough body hit test in world space (the renderer offers a pixel-accurate one).
    public func bodyContains(_ p: Vec2, tolerance: Double = 4) -> Bool {
        let local = (p - body.position).rotated(by: -body.heading)
        let s = body.scale
        // Cephalothorax ellipse + abdomen ellipse.
        let ceph = pow(local.x / (11 * s + tolerance), 2) + pow(local.y / (9 * s + tolerance), 2) <= 1
        let abdC = local - Vec2(-20 * s, 0)
        let abd = pow(abdC.x / (15 * s + tolerance), 2) + pow(abdC.y / (11 * s + tolerance), 2) <= 1
        return ceph || abd
    }

    public var canBeDragged: Bool {
        save.settings.draggingEnabled && state != .molting
    }

    /// Starts carrying the spider. Returns false when not allowed.
    @discardableResult
    public func beginDrag(at p: Vec2) -> Bool {
        if hideSeekFound(at: p) { return false }
        guard canBeDragged else { return false }
        if state == .attacking || state == .eating {
            if let idx = insectIndex(targetInsect) { insects[idx].phase = .leaving }
            targetInsect = nil
        }
        body.beginHeld(at: p)
        save.stats.timesDragged += 1
        fear = min(1, fear + 0.15 * (0.5 + personality.shyness) * (0.5 + save.settings.interactionIntensity))
        enter(.held)
        emit(.pickedUp)
        return true
    }

    public func drag(to p: Vec2) {
        guard state == .held else { return }
        body.updateHeld(target: terrain.clamp(p))
    }

    /// Releases the spider: it drops on a dragline from the release point.
    public func endDrag(velocity: Vec2) {
        guard state == .held else { return }
        body.beginFall(initialVelocity: velocity * 0.5)
        enter(.falling)
        emit(.dropped)
        save.appendHistory(HistoryEvent(date: perception.date, kind: .dropped, detail: tr("Lasciato cadere", "Dropped")), cap: config.maxHistoryEvents)
    }

    /// A click on the spider without dragging.
    public func poke(at p: Vec2) {
        if hideSeekFound(at: p) { return }
        guard state != .held, state != .falling, !isFocusing else { return }
        save.stats.timesPoked += 1
        emit(.poked)
        let intensity = save.settings.interactionIntensity
        // Bold, hungry spiders sometimes lunge at the finger instead of fleeing.
        if personality.aggression > 0.65 && save.spider.hunger > 0.5 && rng.chance(0.3) && body.isGrounded {
            body.beginJump(to: p, terrain: terrain)
            save.stats.cursorPounces += 1
            return
        }
        startle(source: p, strength: 0.25 + 0.45 * intensity * (0.5 + personality.shyness))
    }

    /// Gentle stroking over the spider. `amount` is the stroke length in points.
    public func pet(amount: Double) {
        guard [.idle, .resting, .grooming, .watchingCursor, .walking, .exploring, .sleeping, .climbingWeb, .hanging].contains(state) else { return }
        petAccumulator += amount
        if [.walking, .exploring, .climbingWeb].contains(state) { enter(.idle) }
        guard petAccumulator > 90 * max(body.scale, 0.7) else { return }
        petAccumulator = 0
        // Not every spider enjoys it: scared, angry or very shy spiders push back.
        guard pettingLiking > 0.3 else {
            show(.annoyed)
            fear = min(1, fear + 0.03)
            return
        }
        show(.love, duration: 2.2)
        anger = max(0, anger - 0.25)
        save.stats.timesPetted += 1
        fear = max(0, fear - 0.25)
        petGlow = 1
        boredom = max(0, boredom - 0.1)
        emit(.petted)
        addXP(Progression.xpPerPet)
        if save.stats.timesPetted % 25 == 1 {
            save.appendHistory(HistoryEvent(date: perception.date, kind: .petted, detail: tr("Coccole ricevute: ", "Cuddles received: ") + "\(save.stats.timesPetted)"), cap: config.maxHistoryEvents)
        }
    }

    /// Cursor dragged (button down) across the web: cuts threads.
    @discardableResult
    public func cutWeb(from a: Vec2, to b: Vec2) -> Int {
        guard save.settings.webBreakingEnabled, let w = web else { return 0 }
        let n = w.cut(from: a, to: b)
        guard n > 0 else { return 0 }
        lastUserCut = simTime
        emit(.webDamaged(threads: n))
        if body.position.distance(to: w.hub) < w.radius * 1.3 {
            startle(source: b, strength: 0.1 + Double(n) * 0.03)
        }
        save.web = w.blueprint
        return n
    }

    /// Cursor moved quickly over the silk without clicking: vibrates it.
    public func brushWeb(at p: Vec2, speed: Double) {
        guard let w = web, w.distanceToSilk(p) < 6 else { return }
        w.pluck(at: p, strength: min(speed / 400, 2), radius: 45)
    }

    /// Brings the spider to a point (menu "Richiama"), walking if close, else re-appearing there.
    public func summon(to p: Vec2) {
        let target = terrain.clamp(p)
        if state == .held || state == .falling || state == .hanging { body.land() }
        if body.position.distance(to: target) > 900 || !terrain.contains(body.position) {
            body.teleport(to: target)
            enter(.idle)
        } else {
            enter(.walking)
            self.target = target
        }
    }
}
