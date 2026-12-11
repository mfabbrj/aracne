import Foundation

public enum ThreadKind: String, Codable, Sendable {
    case anchor      // ancoraggio: frame → surface
    case frame       // cornice
    case radial      // raggi
    case hub         // collegamento: ring around the hub
    case spiral      // spirale di cattura (sticky)
    case safety      // filo di sicurezza: hub → retreat
}

public struct WebNode: Sendable {
    public var p: Vec2
    var prev: Vec2
    public let home: Vec2
    public let pinned: Bool
}

public struct WebThread: Sendable {
    public let a: Int
    public let b: Int
    public let kind: ThreadKind
    let rest: Double
    public var built = false
    public var intact = true
}

/// Short-lived fragment of a broken thread, for rendering only.
public struct SilkDebris: Sendable {
    public var a: Vec2
    public var b: Vec2
    public var velocity: Vec2
    public var age: Double
    public static let lifetime = 1.6
}

/// One construction task: lay silk along `threads` (a contiguous chain) starting at node `from`.
public struct BuildStep: Sendable {
    public let from: Int
    public let threads: [Int]
    public let path: [Int]        // node path, path[0] == from
}

/// Serializable description of a web, enough to regenerate it exactly.
public struct WebBlueprint: Codable, Equatable, Sendable {
    public var seed: UInt64
    public var hub: Vec2
    public var radius: Double
    public var anchors: [Vec2]
    public var stepsCompleted: Int
    public var brokenThreads: [Int]
    public var createdAt: Date
    /// 2 = anchors cast to the screen edges (1.3.0+); nil = older free-hanging web.
    public var layout: Int? = nil
}

/// Procedural orb web with a simplified Verlet tension simulation.
public final class SpiderWeb {
    public private(set) var nodes: [WebNode] = []
    public private(set) var threads: [WebThread] = []
    public private(set) var debris: [SilkDebris] = []
    public let hub: Vec2
    public let radius: Double
    public let blueprint0: WebBlueprint
    public private(set) var plan: [BuildStep] = []
    public private(set) var stepsCompleted = 0
    public private(set) var isAsleep = false
    /// Incremented whenever anything visible changes (renderer redraw trigger).
    public private(set) var revision = 0
    public private(set) var hubNode = 0
    public private(set) var radialEnds: [Int] = []
    private var calmTime = 0.0
    public let createdAt: Date

    public var isComplete: Bool { stepsCompleted >= plan.count }
    public var buildProgress: Double { plan.isEmpty ? 1 : Double(stepsCompleted) / Double(plan.count) }

    // MARK: Construction

    public convenience init(hub: Vec2, radius: Double, terrain: Terrain, seed: UInt64, config: SimulationConfig = .standard) {
        var rng = SeededRandom(seed: seed)
        var anchors = SpiderWeb.edgeAnchors(hub: hub, radius: radius, terrain: terrain, rng: &rng)
        if anchors.count < 3 {
            // No screen edge within reach: fall back to free anchors around the hub.
            anchors = []
            let base = rng.range(0, 2 * .pi)
            for i in 0..<5 {
                let a = base + Double(i) * 2 * .pi / 5 + rng.range(-0.25, 0.25)
                anchors.append(terrain.clamp(hub + Vec2.fromAngle(a, length: radius * rng.range(1.35, 1.6))))
            }
        }
        self.init(blueprint: WebBlueprint(seed: seed, hub: hub, radius: radius, anchors: anchors,
                                          stepsCompleted: 0, brokenThreads: [], createdAt: Date(), layout: 2), config: config)
    }

    /// Anchor points on the edges of the display that contains the hub: rays cast from the hub,
    /// kept when the edge is within reach, then thinned out so they are well spread.
    static func edgeAnchors(hub: Vec2, radius: Double, terrain: Terrain, rng: inout SeededRandom) -> [Vec2] {
        guard let region = terrain.region(containing: hub) else { return [] }
        let reach = radius * 2.8
        var hits: [(angle: Double, dist: Double, p: Vec2)] = []
        let n = 72
        let jitter = rng.range(0, 2 * .pi / Double(n))
        for i in 0..<n {
            let a = jitter + Double(i) * 2 * .pi / Double(n)
            let d = Vec2.fromAngle(a, length: 1)
            var t = Double.infinity
            if d.x > 1e-6 { t = min(t, (region.maxX - hub.x) / d.x) }
            if d.x < -1e-6 { t = min(t, (region.minX - hub.x) / d.x) }
            if d.y > 1e-6 { t = min(t, (region.maxY - hub.y) / d.y) }
            if d.y < -1e-6 { t = min(t, (region.minY - hub.y) / d.y) }
            guard t.isFinite, t > radius * 1.1, t < reach else { continue }
            hits.append((a, t, hub + d * (t - 1)))
        }
        // Greedy: shortest first, at least ~30° apart.
        var chosen: [(angle: Double, dist: Double, p: Vec2)] = []
        for h in hits.sorted(by: { $0.dist < $1.dist }) where chosen.count < 5 {
            if chosen.allSatisfy({ abs(wrapAngle($0.angle - h.angle)) > 0.5 }) { chosen.append(h) }
        }
        return chosen.sorted { $0.angle < $1.angle }.map(\.p)
    }

    public init(blueprint: WebBlueprint, config: SimulationConfig = .standard) {
        blueprint0 = blueprint
        hub = blueprint.hub
        radius = blueprint.radius
        createdAt = blueprint.createdAt
        var rng = SeededRandom(seed: blueprint.seed)
        let radialCount = Int(rng.range(Double(config.webRadialCount.lowerBound), Double(config.webRadialCount.upperBound) + 0.99))
        let ringCount = Int(rng.range(Double(config.webRingCount.lowerBound), Double(config.webRingCount.upperBound) + 0.99))

        func addNode(_ p: Vec2, pinned: Bool = false) -> Int {
            nodes.append(WebNode(p: p, prev: p, home: p, pinned: pinned)); return nodes.count - 1
        }
        func addThread(_ a: Int, _ b: Int, _ k: ThreadKind) -> Int {
            let rest = nodes[a].home.distance(to: nodes[b].home) * 0.985
            threads.append(WebThread(a: a, b: b, kind: k, rest: rest)); return threads.count - 1
        }

        hubNode = addNode(hub)

        // Radial ends (frame vertices), slightly irregular like a real web.
        let start = rng.range(0, 2 * .pi)
        var angles: [Double] = []
        for i in 0..<radialCount {
            angles.append(start + Double(i) * 2 * .pi / Double(radialCount) + rng.range(-0.12, 0.12))
        }
        var ends: [Int] = []
        var endRadius: [Double] = []
        for a in angles {
            let r = radius * rng.range(0.9, 1.08)
            endRadius.append(r)
            ends.append(addNode(hub + Vec2.fromAngle(a, length: r)))
        }
        radialEnds = ends

        // Ring nodes along each radial. The capture spiral climbs a little per radial.
        let innerF = 0.16, outerF = 0.93
        var ringNodes = [[Int]](repeating: [], count: radialCount)
        for (ri, a) in angles.enumerated() {
            for k in 0..<ringCount {
                let f = innerF + (outerF - innerF) * (Double(k) + Double(ri) / Double(radialCount)) / Double(ringCount)
                ringNodes[ri].append(addNode(hub + Vec2.fromAngle(a, length: endRadius[ri] * min(f, 0.97))))
            }
        }

        // Anchors: pinned surface points, each tied to the nearest frame vertex.
        var anchorThreads: [(Int, Int)] = []
        for ap in blueprint.anchors {
            let pinnedNode = addNode(ap, pinned: true)
            let nearest = ends.min { nodes[$0].home.distance(to: ap) < nodes[$1].home.distance(to: ap) }!
            anchorThreads.append((pinnedNode, nearest))
        }

        var steps: [BuildStep] = []
        // 1. Anchor lines, laid from the surface to the frame.
        for (pn, fv) in anchorThreads {
            let t = addThread(pn, fv, .anchor)
            steps.append(BuildStep(from: pn, threads: [t], path: [pn, fv]))
        }
        // 2. Frame polygon.
        let firstFrameVertex = anchorThreads.first?.1 ?? ends[0]
        let startIdx = ends.firstIndex(of: firstFrameVertex) ?? 0
        for j in 0..<radialCount {
            let i0 = ends[(startIdx + j) % radialCount], i1 = ends[(startIdx + j + 1) % radialCount]
            let t = addThread(i0, i1, .frame)
            steps.append(BuildStep(from: i0, threads: [t], path: [i0, i1]))
        }
        // 3. Radials, from the hub outward.
        for ri in 0..<radialCount {
            var chain = [hubNode] + ringNodes[ri] + [ends[ri]]
            var ts: [Int] = []
            for k in 0..<(chain.count - 1) { ts.append(addThread(chain[k], chain[k + 1], .radial)) }
            steps.append(BuildStep(from: hubNode, threads: ts, path: chain))
            chain.removeAll()
        }
        // 4. Hub ring (connection threads) around the innermost ring.
        var hubThreads: [Int] = []
        var hubPath: [Int] = []
        for ri in 0..<radialCount {
            let a = ringNodes[ri][0], b = ringNodes[(ri + 1) % radialCount][0]
            hubThreads.append(addThread(a, b, .hub))
            hubPath.append(a)
        }
        hubPath.append(ringNodes[0][0])
        steps.append(BuildStep(from: hubPath[0], threads: hubThreads, path: hubPath))
        // 5. Capture spiral, outside-in, one turn per step.
        for k in stride(from: ringCount - 1, through: 1, by: -1) {
            var ts: [Int] = []
            var path: [Int] = []
            for ri in 0..<radialCount {
                let a = ringNodes[ri][k]
                // Wrap to the next radial; on the last radial connect to the next ring down (spiral).
                let b = ri == radialCount - 1 ? ringNodes[0][max(k - 1, 0)] : ringNodes[ri + 1][k]
                ts.append(addThread(a, b, .spiral))
                path.append(a)
            }
            path.append(ri0Next(ringNodes, k))
            steps.append(BuildStep(from: path[0], threads: ts, path: path))
        }
        // 6. Safety line from the hub to the highest anchor (retreat).
        if let top = anchorThreads.max(by: { nodes[$0.0].home.y < nodes[$1.0].home.y }) {
            let t = addThread(hubNode, top.0, .safety)
            steps.append(BuildStep(from: hubNode, threads: [t], path: [hubNode, top.0]))
        }
        plan = steps

        // Restore persisted progress.
        let done = min(blueprint.stepsCompleted, plan.count)
        for s in 0..<done { for t in plan[s].threads { threads[t].built = true } }
        stepsCompleted = done
        for t in blueprint.brokenThreads where t < threads.count { threads[t].intact = false }
    }

    private func ri0Next(_ ringNodes: [[Int]], _ k: Int) -> Int { ringNodes[0][max(k - 1, 0)] }

    public var blueprint: WebBlueprint {
        var b = blueprint0
        b.stepsCompleted = stepsCompleted
        b.brokenThreads = threads.indices.filter { threads[$0].built && !threads[$0].intact }
        return b
    }

    /// Next construction step, if any.
    public var nextStep: BuildStep? { isComplete ? nil : plan[stepsCompleted] }

    /// Marks threads of the current step as laid up to (and including) path index `upTo`.
    public func layProgress(step: BuildStep, upTo pathIndex: Int) {
        guard pathIndex >= 1 else { return }
        for i in 0..<min(pathIndex, step.threads.count) where !threads[step.threads[i]].built {
            threads[step.threads[i]].built = true
            threads[step.threads[i]].intact = true
            touch()
            pluck(at: nodes[threads[step.threads[i]].b].p, strength: 0.6, radius: 30)
        }
    }

    public func completeCurrentStep() {
        guard let s = nextStep else { return }
        for t in s.threads { threads[t].built = true; threads[t].intact = true }
        stepsCompleted += 1
        touch()
    }

    // MARK: Damage & repair

    public var brokenThreadIndices: [Int] { threads.indices.filter { threads[$0].built && !threads[$0].intact } }

    /// Fraction of planned silk that is laid and intact.
    public var integrity: Double {
        let built = threads.filter { $0.built }
        guard !built.isEmpty else { return 0 }
        return Double(built.filter { $0.intact }.count) / Double(threads.count)
    }

    /// Fraction of laid silk that is broken.
    public var damage: Double {
        let built = threads.filter { $0.built }
        guard !built.isEmpty else { return 0 }
        return Double(built.filter { !$0.intact }.count) / Double(built.count)
    }

    /// Cuts every thread crossed by segment p0→p1. Returns how many broke.
    @discardableResult
    public func cut(from p0: Vec2, to p1: Vec2) -> Int {
        guard distanceToSegment(hub, p0, p1) < radius * 1.8 else { return 0 }
        var count = 0
        for i in threads.indices where threads[i].built && threads[i].intact {
            let a = nodes[threads[i].a].p, b = nodes[threads[i].b].p
            if segmentsIntersect(p0, p1, a, b) {
                threads[i].intact = false
                count += 1
                let mid = a.lerp(to: b, 0.5)
                let push = (p1 - p0).normalized * 40
                debris.append(SilkDebris(a: a, b: a.lerp(to: mid, 0.85), velocity: push + Vec2(0, -10), age: 0))
                debris.append(SilkDebris(a: b, b: b.lerp(to: mid, 0.85), velocity: push + Vec2(0, -10), age: 0))
            }
        }
        if count > 0 {
            pluck(at: p1, strength: 3, radius: radius)
            touch()
        }
        return count
    }

    /// Re-lays one broken thread.
    public func repair(thread i: Int) {
        guard threads.indices.contains(i) else { return }
        threads[i].intact = true
        nodes[threads[i].a].prev = nodes[threads[i].a].p
        touch()
    }

    // MARK: Interaction queries

    public func nearestNode(to p: Vec2, builtOnly: Bool = true) -> Int? {
        var best: Int?
        var bestD = Double.infinity
        let usable = builtOnly ? nodesWithIntactThreads() : Set(nodes.indices)
        for i in usable {
            let d = nodes[i].p.distance(to: p)
            if d < bestD { bestD = d; best = i }
        }
        return best
    }

    func nodesWithIntactThreads() -> Set<Int> {
        var s = Set<Int>()
        for t in threads where t.built && t.intact { s.insert(t.a); s.insert(t.b) }
        return s
    }

    /// Distance from p to the nearest intact thread.
    public func distanceToSilk(_ p: Vec2) -> Double {
        guard p.distance(to: hub) < radius * 1.8 else { return .infinity }
        var best = Double.infinity
        for t in threads where t.built && t.intact {
            best = min(best, distanceToSegment(p, nodes[t.a].p, nodes[t.b].p))
        }
        return best
    }

    /// Checks whether a flying insect moving p0→p1 hits sticky silk; returns the node it sticks to.
    public func captureCheck(from p0: Vec2, to p1: Vec2) -> Int? {
        guard p1.distance(to: hub) < radius * 1.1 else { return nil }
        for t in threads where t.built && t.intact && (t.kind == .spiral || t.kind == .radial || t.kind == .hub) {
            let a = nodes[t.a].p, b = nodes[t.b].p
            if segmentsIntersect(p0, p1, a, b) {
                return a.distance(to: p1) < b.distance(to: p1) ? t.a : t.b
            }
        }
        return nil
    }

    /// Adds an impulse to nodes near p (vibration).
    public func pluck(at p: Vec2, strength: Double, radius r: Double) {
        for i in nodes.indices where !nodes[i].pinned {
            let d = nodes[i].p.distance(to: p)
            guard d < r else { continue }
            let falloff = 1 - d / r
            let dir = Vec2.fromAngle(Double(i) * 2.399)
            nodes[i].prev = nodes[i].prev - dir * (strength * falloff * 0.6)
        }
        isAsleep = false
        calmTime = 0
    }

    // MARK: Simulation

    public func step(dt: Double, wind: Vec2) {
        // Debris always animates until gone.
        if !debris.isEmpty {
            for i in debris.indices {
                debris[i].age += dt
                debris[i].velocity = debris[i].velocity + Vec2(0, -120) * dt
                debris[i].a = debris[i].a + debris[i].velocity * dt * 0.4
                debris[i].b = debris[i].b + debris[i].velocity * dt
            }
            debris.removeAll { $0.age > SilkDebris.lifetime }
            touch()
        }
        guard !isAsleep else { return }

        let active = nodesWithIntactThreads()
        var connections = [Int](repeating: 0, count: nodes.count)
        for t in threads where t.built && t.intact { connections[t.a] += 1; connections[t.b] += 1 }

        let damping = 0.96
        let dt2 = dt * dt
        var motion = 0.0
        for i in active where !nodes[i].pinned {
            var n = nodes[i]
            let vel = (n.p - n.prev) * damping
            var force = wind
            // Shape memory keeps a well-connected web taut; loose fragments sag under gravity.
            if connections[i] >= 2 { force += (n.home - n.p) * 30 } else { force += Vec2(0, -60) }
            n.prev = n.p
            n.p = n.p + vel + force * dt2
            motion += vel.lengthSquared
            nodes[i] = n
        }
        for _ in 0..<3 {
            for t in threads where t.built && t.intact {
                let pa = nodes[t.a].p, pb = nodes[t.b].p
                let delta = pb - pa
                let d = delta.length
                guard d > t.rest, d > 1e-6 else { continue }   // silk resists stretch only
                let corr = delta * ((d - t.rest) / d * 0.5)
                let pinA = nodes[t.a].pinned, pinB = nodes[t.b].pinned
                if !pinA && !pinB {
                    nodes[t.a].p = pa + corr; nodes[t.b].p = pb - corr
                } else if !pinA {
                    nodes[t.a].p = pa + corr * 2
                } else if !pinB {
                    nodes[t.b].p = pb - corr * 2
                }
            }
        }
        touch()
        if motion < 0.0004 && wind.lengthSquared < 1 {
            calmTime += dt
            if calmTime > 0.8 { isAsleep = true }
        } else {
            calmTime = 0
        }
    }

    public func wake() { isAsleep = false; calmTime = 0 }

    private func touch() { revision &+= 1 }

    /// Bounding rect of everything drawn (anchors included).
    public var bounds: Rect {
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for n in nodes { minX = min(minX, n.p.x); minY = min(minY, n.p.y); maxX = max(maxX, n.p.x); maxY = max(maxY, n.p.y) }
        for d in debris { for p in [d.a, d.b] { minX = min(minX, p.x); minY = min(minY, p.y); maxX = max(maxX, p.x); maxY = max(maxY, p.y) } }
        return Rect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
