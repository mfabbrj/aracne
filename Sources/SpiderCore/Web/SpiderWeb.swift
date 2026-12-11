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
    /// nil = pre-1.3.0 free-hanging web; 2 = orb with anchor lines to the screen edges;
    /// 3 = corner web: anchors are [corner, end on edge 1, end on edge 2].
    public var layout: Int? = nil
    /// Character of the web (density, neatness, decoration). nil = plain web from before 1.7.
    public var style: WebStyle? = nil
}

public enum WebShape: String, Codable, Sendable {
    case triangle   // corner web filling the corner
    case orb        // round (or oval) orb with anchor lines to the edges
    case tangle     // irregular cobweb in a corner, with sticky lines down to the edges
}

public enum WebDecoration: String, Codable, Sendable {
    case none
    case zigzag     // stabilimentum: a white zigzag band through the hub
    case cross      // four zigzag arms in an X
    case word       // a short word written in silk
}

/// How a web turns out: shy spiders spin small dense webs, bold ones large open webs,
/// old or starving spiders sloppier ones. Sometimes a decoration is added.
public struct WebStyle: Codable, Equatable, Sendable {
    public var ringDelta = 0
    public var radialDelta = 0
    /// 0 = neat, 1 = very irregular.
    public var wobble = 0.0
    public var decoration: WebDecoration = .none
    public var word: String?
    /// Shape chosen for a corner site (nil = triangle, as before 1.8).
    public var shape: WebShape?
    /// Orb squashed into an ellipse: aspect > 1 along `tilt`, never larger than the round web.
    public var aspect: Double?
    public var tilt: Double?

    public init(ringDelta: Int = 0, radialDelta: Int = 0, wobble: Double = 0, decoration: WebDecoration = .none, word: String? = nil,
                shape: WebShape? = nil, aspect: Double? = nil, tilt: Double? = nil) {
        self.ringDelta = ringDelta; self.radialDelta = radialDelta; self.wobble = wobble
        self.decoration = decoration; self.word = word
        self.shape = shape; self.aspect = aspect; self.tilt = tilt
    }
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
    public var style: WebStyle { blueprint0.style ?? WebStyle() }
    /// Unit direction of the decoration band: vertical on an orb, towards the open side on a corner web.
    public var decorationAxis: Vec2 {
        if blueprint0.layout == 3, let c = blueprint0.anchors.first { return (hub - c).normalized }
        return Vec2(0, 1)
    }
    public var buildProgress: Double { plan.isEmpty ? 1 : Double(stepsCompleted) / Double(plan.count) }

    // MARK: Construction

    public convenience init(hub: Vec2, radius: Double, terrain: Terrain, seed: UInt64, style: WebStyle? = nil, config: SimulationConfig = .standard) {
        var rng = SeededRandom(seed: seed)
        if style?.shape != .orb, let corner = SpiderWeb.cornerFrame(hub: hub, radius: radius, terrain: terrain, rng: &rng) {
            self.init(blueprint: WebBlueprint(seed: seed, hub: corner.hub, radius: radius, anchors: corner.frame,
                                              stepsCompleted: 0, brokenThreads: [], createdAt: Date(),
                                              layout: style?.shape == .tangle ? 5 : 3, style: style), config: config)
            return
        }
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
                                          stepsCompleted: 0, brokenThreads: [], createdAt: Date(), layout: 2, style: style), config: config)
    }

    /// A hub close to two edges of its display gets a triangular web filling that corner.
    static func cornerFrame(hub: Vec2, radius: Double, terrain: Terrain, rng: inout SeededRandom) -> (hub: Vec2, frame: [Vec2])? {
        guard let r = terrain.region(containing: hub) else { return nil }
        let left = hub.x - r.minX < r.maxX - hub.x, low = hub.y - r.minY < r.maxY - hub.y
        let dx = left ? hub.x - r.minX : r.maxX - hub.x, dy = low ? hub.y - r.minY : r.maxY - hub.y
        guard dx < radius * 2.2, dy < radius * 2.2 else { return nil }
        let c = Vec2(left ? r.minX + 0.5 : r.maxX - 0.5, low ? r.minY + 0.5 : r.maxY - 0.5)
        let ex = Vec2(left ? 1 : -1, 0), ey = Vec2(0, low ? 1 : -1)
        let lx = radius * rng.range(2.6, 3.2), ly = radius * rng.range(2.6, 3.2)
        let h = c + ex * (lx * rng.range(0.31, 0.36)) + ey * (ly * rng.range(0.31, 0.36))
        return (h, [c, c + ex * lx, c + ey * ly])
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
        let st = blueprint.style ?? WebStyle()
        let radialCount = max(6, Int(rng.range(Double(config.webRadialCount.lowerBound), Double(config.webRadialCount.upperBound) + 0.99)) + st.radialDelta)
        let ringCount = max(3, Int(rng.range(Double(config.webRingCount.lowerBound), Double(config.webRingCount.upperBound) + 0.99)) + st.ringDelta)
        // Separate stream, so plain webs keep the exact geometry they always had.
        var wob = SeededRandom(seed: blueprint.seed ^ 0x5EED_BEEF)

        func addNode(_ p: Vec2, pinned: Bool = false) -> Int {
            nodes.append(WebNode(p: p, prev: p, home: p, pinned: pinned)); return nodes.count - 1
        }
        func addThread(_ a: Int, _ b: Int, _ k: ThreadKind) -> Int {
            let rest = nodes[a].home.distance(to: nodes[b].home) * 0.985
            threads.append(WebThread(a: a, b: b, kind: k, rest: rest)); return threads.count - 1
        }

        hubNode = addNode(hub)
        if blueprint.layout == 5 && blueprint.anchors.count == 3 {
            buildTangle(blueprint, rng: &rng)
            restore(blueprint)
            return
        }

        let isCorner = blueprint.layout == 3 && blueprint.anchors.count == 3
        let radials = isCorner ? radialCount + 1 : radialCount

        // Radial ends (frame vertices), slightly irregular like a real web.
        let start = rng.range(0, 2 * .pi)
        var angles: [Double] = []
        for i in 0..<radials {
            angles.append(start + Double(i) * 2 * .pi / Double(radials) + rng.range(-0.12, 0.12))
        }
        if isCorner {
            // One radial into each sharp tip, so the silk fills the whole triangle.
            for tip in [blueprint.anchors[1], blueprint.anchors[2]] {
                let ta = (tip - hub).angle
                if let i = angles.indices.min(by: { abs(wrapAngle(angles[$0] - ta)) < abs(wrapAngle(angles[$1] - ta)) }) { angles[i] = ta - 0.03 * (i % 2 == 0 ? 1 : -1) }
            }
            angles.sort { wrapAngle($0 - start) < wrapAngle($1 - start) }
        }
        var ends: [Int] = []
        var endRadius: [Double] = []
        // Corner web: radials end on the two screen edges (glued there) or on the free diagonal frame line.
        var diagonal: [(t: Double, node: Int)] = []
        if isCorner {
            let c = blueprint.anchors[0], a = blueprint.anchors[1], b = blueprint.anchors[2]
            for ang in angles {
                let d = Vec2.fromAngle(ang, length: 1)
                var best = (dist: Double.infinity, onDiagonal: false, t: 0.0)
                let sides: [(Vec2, Vec2, Bool)] = [(c, a, false), (c, b, false), (a, b, true)]
                for (p, q, diag) in sides {
                    if let (dist, t) = SpiderWeb.ray(hub, d, hits: p, q), dist < best.dist { best = (dist, diag, t) }
                }
                let len = best.dist.isFinite ? best.dist - 0.5 : radius
                endRadius.append(len)
                let n = addNode(hub + d * len, pinned: !best.onDiagonal)
                ends.append(n)
                if best.onDiagonal { diagonal.append((best.t, n)) }
            }
        } else {
            let asp = st.aspect ?? 1, tilt = st.tilt ?? 0
            for a in angles {
                var r = radius * rng.range(0.9, 1.08)
                if asp > 1 {
                    // Ellipse with its long axis along `tilt`, scaled so it never exceeds the round web.
                    let c = cos(a - tilt), s = sin(a - tilt)
                    r *= 1 / (sqrt(pow(c / asp, 2) + pow(s * asp, 2)) * asp)
                }
                endRadius.append(r)
                ends.append(addNode(hub + Vec2.fromAngle(a, length: r)))
            }
        }
        radialEnds = ends

        // Ring nodes along each radial. The capture spiral climbs a little per radial.
        let innerF = 0.16, outerF = 0.93
        let rings = ringCount
        var ringNodes = [[Int]](repeating: [], count: radials)
        for (ri, a) in angles.enumerated() {
            for k in 0..<rings {
                var f = innerF + (outerF - innerF) * (Double(k) + Double(ri) / Double(radials)) / Double(rings)
                if st.wobble > 0 { f += wob.range(-1, 1) * st.wobble * 0.32 * (outerF - innerF) / Double(rings) }
                ringNodes[ri].append(addNode(hub + Vec2.fromAngle(a, length: endRadius[ri] * min(f, 0.97))))
            }
        }

        // Anchors: pinned surface points, each tied to the nearest frame vertex.
        var anchorThreads: [(Int, Int)] = []
        var steps: [BuildStep] = []
        var safetyTarget: Int?
        if isCorner {
            // Bridge line along the diagonal, edge to edge, through the radial ends that rest on it.
            let a = addNode(blueprint.anchors[1], pinned: true), b = addNode(blueprint.anchors[2], pinned: true)
            let chain = [a] + diagonal.sorted { $0.t < $1.t }.map(\.node) + [b]
            var ts: [Int] = []
            for k in 0..<(chain.count - 1) { ts.append(addThread(chain[k], chain[k + 1], .frame)) }
            steps.append(BuildStep(from: a, threads: ts, path: chain))
            safetyTarget = addNode(blueprint.anchors[0], pinned: true)
        }
        for ap in (isCorner ? [] : blueprint.anchors) {
            let pinnedNode = addNode(ap, pinned: true)
            let nearest = ends.min { nodes[$0].home.distance(to: ap) < nodes[$1].home.distance(to: ap) }!
            anchorThreads.append((pinnedNode, nearest))
        }

        // 1. Anchor lines, laid from the surface to the frame.
        for (pn, fv) in anchorThreads {
            let t = addThread(pn, fv, .anchor)
            steps.append(BuildStep(from: pn, threads: [t], path: [pn, fv]))
        }
        // 2. Frame polygon.
        let firstFrameVertex = anchorThreads.first?.1 ?? ends[0]
        let startIdx = ends.firstIndex(of: firstFrameVertex) ?? 0
        for j in 0..<(isCorner ? 0 : radials) {
            let i0 = ends[(startIdx + j) % radials], i1 = ends[(startIdx + j + 1) % radials]
            let t = addThread(i0, i1, .frame)
            steps.append(BuildStep(from: i0, threads: [t], path: [i0, i1]))
        }
        // 3. Radials, from the hub outward.
        for ri in 0..<radials {
            var chain = [hubNode] + ringNodes[ri] + [ends[ri]]
            var ts: [Int] = []
            for k in 0..<(chain.count - 1) { ts.append(addThread(chain[k], chain[k + 1], .radial)) }
            steps.append(BuildStep(from: hubNode, threads: ts, path: chain))
            chain.removeAll()
        }
        // 4. Hub ring (connection threads) around the innermost ring.
        var hubThreads: [Int] = []
        var hubPath: [Int] = []
        for ri in 0..<radials {
            let a = ringNodes[ri][0], b = ringNodes[(ri + 1) % radials][0]
            hubThreads.append(addThread(a, b, .hub))
            hubPath.append(a)
        }
        hubPath.append(ringNodes[0][0])
        steps.append(BuildStep(from: hubPath[0], threads: hubThreads, path: hubPath))
        // 5. Capture spiral, outside-in, one turn per step.
        for k in stride(from: rings - 1, through: 1, by: -1) {
            var ts: [Int] = []
            var path: [Int] = []
            for ri in 0..<radials {
                let a = ringNodes[ri][k]
                // Wrap to the next radial; on the last radial connect to the next ring down (spiral).
                let b = ri == radials - 1 ? ringNodes[0][max(k - 1, 0)] : ringNodes[ri + 1][k]
                ts.append(addThread(a, b, .spiral))
                path.append(a)
            }
            path.append(ri0Next(ringNodes, k))
            steps.append(BuildStep(from: path[0], threads: ts, path: path))
        }
        // 6. Safety line from the hub to the highest anchor (retreat).
        if let c = safetyTarget {
            let t = addThread(hubNode, c, .safety)
            steps.append(BuildStep(from: hubNode, threads: [t], path: [hubNode, c]))
        } else if let top = anchorThreads.max(by: { nodes[$0.0].home.y < nodes[$1.0].home.y }) {
            let t = addThread(hubNode, top.0, .safety)
            steps.append(BuildStep(from: hubNode, threads: [t], path: [hubNode, top.0]))
        }
        plan = steps
        restore(blueprint)
    }

    /// Persisted progress and damage.
    private func restore(_ blueprint: WebBlueprint) {
        let done = min(blueprint.stepsCompleted, plan.count)
        for s in 0..<done { for t in plan[s].threads { threads[t].built = true } }
        stepsCompleted = done
        for t in blueprint.brokenThreads where t < threads.count { threads[t].intact = false }
    }

    /// Cobweb: an irregular tangle filling a corner, framed by lines between the two edges,
    /// with sticky "gumfoot" lines running down to the edges.
    private func buildTangle(_ bp: WebBlueprint, rng: inout SeededRandom) {
        let c = bp.anchors[0], a = bp.anchors[1], b = bp.anchors[2]
        let ex = (a - c).normalized, ey = (b - c).normalized
        let lx = c.distance(to: a) * 0.72, ly = c.distance(to: b) * 0.72
        func node(_ p: Vec2, pinned: Bool) -> Int {
            nodes.append(WebNode(p: p, prev: p, home: p, pinned: pinned)); return nodes.count - 1
        }
        func thread(_ i: Int, _ j: Int, _ k: ThreadKind) -> Int {
            threads.append(WebThread(a: i, b: j, kind: k, rest: nodes[i].home.distance(to: nodes[j].home) * 0.985)); return threads.count - 1
        }
        var pinsX: [Int] = [], pinsY: [Int] = []
        for k in 0..<6 {
            let f = 0.1 + Double(k) * 0.15 + rng.range(-0.04, 0.04)
            pinsX.append(node(c + ex * (lx * f) + ey * 0.5, pinned: true))
            pinsY.append(node(c + ey * (ly * f) + ex * 0.5, pinned: true))
        }
        var inner: [Int] = [hubNode]
        var tries = 0
        while inner.count < 30 && tries < 400 {
            tries += 1
            let u = pow(rng.unit(), 1.15) * 0.8, v = pow(rng.unit(), 1.15) * 0.8
            guard u + v < 0.85, u > 0.05, v > 0.05 else { continue }
            inner.append(node(c + ex * (lx * u) + ey * (ly * v), pinned: false))
        }
        var steps: [BuildStep] = []
        var linked = Set<[Int]>()
        func link(_ i: Int, _ j: Int, _ k: ThreadKind) {
            let key = [min(i, j), max(i, j)]
            guard i != j, !linked.contains(key) else { return }
            linked.insert(key)
            let t = thread(i, j, k)
            steps.append(BuildStep(from: i, threads: [t], path: [i, j]))
        }
        // Frame: a few short lines bridging the corner from one edge to the other.
        for k in [1, 2, 4] { link(pinsX[k], pinsY[min(5, k + Int(rng.unit() * 2))], .frame) }
        // Tangle: every inner node tied to its nearest neighbours and to an edge, from the corner outwards.
        let ordered = inner.sorted { nodes[$0].home.distance(to: c) < nodes[$1].home.distance(to: c) }
        for i in ordered {
            let p = nodes[i].home
            let pins = (pinsX + pinsY).sorted { nodes[$0].home.distance(to: p) < nodes[$1].home.distance(to: p) }
            link(pins[0], i, .anchor)
            let near = inner.filter { $0 != i }.sorted { nodes[$0].home.distance(to: p) < nodes[$1].home.distance(to: p) }
            for j in near.prefix(rng.chance(0.4) ? 4 : 3) where nodes[j].home.distance(to: p) < (lx + ly) * 0.22 { link(i, j, .radial) }
        }
        // Gumfoot lines: sticky threads dropped straight from the outer tangle to the nearer edge,
        // glued there, where crawling prey gets caught.
        for i in ordered.suffix(8) {
            let p = nodes[i].home
            let alongX = (p - c).dot(ex), alongY = (p - c).dot(ey)
            let foot = alongY < alongX ? c + ex * alongX + ey * 0.5 : c + ey * alongY + ex * 0.5
            link(i, node(foot, pinned: true), .spiral)
        }
        radialEnds = pinsX + pinsY
        plan = steps
    }

    /// Distance along the ray origin+dir·s to segment p–q, and where on the segment it lands (0…1).
    static func ray(_ o: Vec2, _ dir: Vec2, hits p: Vec2, _ q: Vec2) -> (Double, Double)? {
        let e = q - p
        let den = dir.x * e.y - dir.y * e.x
        guard abs(den) > 1e-9 else { return nil }
        let w = p - o
        let s = (w.x * e.y - w.y * e.x) / den
        let t = (w.x * dir.y - w.y * dir.x) / den
        guard s > 1e-6, t >= -1e-6, t <= 1 + 1e-6 else { return nil }
        return (s, t)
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

    /// Morning dew on the silk (0…1), drawn as droplets.
    public private(set) var dew = 0.0
    public func setDew(_ v: Double) {
        let v = v.clamped01
        guard abs(v - dew) > 0.04 || (v == 0 && dew != 0) else { return }
        dew = v
        touch()
    }

    /// Bounding rect of everything drawn (anchors included).
    public var bounds: Rect {
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        for n in nodes { minX = min(minX, n.p.x); minY = min(minY, n.p.y); maxX = max(maxX, n.p.x); maxY = max(maxY, n.p.y) }
        for d in debris { for p in [d.a, d.b] { minX = min(minX, p.x); minY = min(minY, p.y); maxX = max(maxX, p.x); maxY = max(maxY, p.y) } }
        return Rect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
