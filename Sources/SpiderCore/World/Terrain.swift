import Foundation

/// Walkable surface: the union of the visible areas of all displays (global coordinates).
public struct Terrain: Sendable, Equatable {
    public var regions: [Rect]

    public init(regions: [Rect]) {
        self.regions = regions.filter { $0.area > 0 }
        if self.regions.isEmpty { self.regions = [Rect(x: 0, y: 0, width: 1440, height: 900)] }
    }

    public var bounds: Rect {
        let minX = regions.map(\.minX).min()!, minY = regions.map(\.minY).min()!
        let maxX = regions.map(\.maxX).max()!, maxY = regions.map(\.maxY).max()!
        return Rect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    public func contains(_ p: Vec2) -> Bool { regions.contains { $0.contains(p) } }

    public func region(containing p: Vec2) -> Rect? { regions.first { $0.contains(p) } }

    /// Nearest walkable point.
    public func clamp(_ p: Vec2) -> Vec2 {
        if contains(p) { return p }
        var best = p, bestD = Double.infinity
        for r in regions {
            let c = r.clamp(p)
            let d = c.distance(to: p)
            if d < bestD { bestD = d; best = c }
        }
        return best
    }

    /// Distance to the nearest edge of the region containing p (0 if outside).
    public func edgeDistance(_ p: Vec2) -> Double {
        guard let r = region(containing: p) else { return 0 }
        return min(p.x - r.minX, r.maxX - p.x, p.y - r.minY, r.maxY - p.y)
    }

    /// Uniform random point, area-weighted across displays, kept `margin` from the edges.
    public func randomPoint(margin: Double, using rng: inout SeededRandom) -> Vec2 {
        let total = regions.reduce(0) { $0 + $1.area }
        var pick = rng.unit() * total
        var r = regions[0]
        for reg in regions {
            pick -= reg.area
            if pick <= 0 { r = reg; break }
        }
        let inner = r.insetBy(min(margin, min(r.width, r.height) * 0.4))
        return Vec2(rng.range(inner.minX, inner.maxX), rng.range(inner.minY, inner.maxY))
    }

    /// A point on the outer edge of a display (insect entry/exit).
    public func randomEdgePoint(using rng: inout SeededRandom) -> Vec2 {
        let r = regions[Int(rng.unit() * Double(regions.count)) % regions.count]
        switch Int(rng.unit() * 4) {
        case 0: return Vec2(r.minX + 2, rng.range(r.minY, r.maxY))
        case 1: return Vec2(r.maxX - 2, rng.range(r.minY, r.maxY))
        case 2: return Vec2(rng.range(r.minX, r.maxX), r.minY + 2)
        default: return Vec2(rng.range(r.minX, r.maxX), r.maxY - 2)
        }
    }
}
