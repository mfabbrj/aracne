import Foundation

/// 2D vector in desktop space (points, y-up like AppKit global coordinates).
public struct Vec2: Hashable, Codable, Sendable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    public init(x: Double, y: Double) { self.x = x; self.y = y }

    public static let zero = Vec2(0, 0)

    public static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x + b.x, a.y + b.y) }
    public static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    public static func * (a: Vec2, s: Double) -> Vec2 { Vec2(a.x * s, a.y * s) }
    public static func * (s: Double, a: Vec2) -> Vec2 { Vec2(a.x * s, a.y * s) }
    public static func / (a: Vec2, s: Double) -> Vec2 { Vec2(a.x / s, a.y / s) }
    public static prefix func - (a: Vec2) -> Vec2 { Vec2(-a.x, -a.y) }
    public static func += (a: inout Vec2, b: Vec2) { a = a + b }
    public static func -= (a: inout Vec2, b: Vec2) { a = a - b }
    public static func *= (a: inout Vec2, s: Double) { a = a * s }

    public var length: Double { (x * x + y * y).squareRoot() }
    public var lengthSquared: Double { x * x + y * y }
    public var angle: Double { atan2(y, x) }

    public var normalized: Vec2 {
        let l = length
        return l > 1e-9 ? self / l : .zero
    }

    /// Counter-clockwise perpendicular.
    public var perpendicular: Vec2 { Vec2(-y, x) }

    public func dot(_ o: Vec2) -> Double { x * o.x + y * o.y }
    public func cross(_ o: Vec2) -> Double { x * o.y - y * o.x }
    public func distance(to o: Vec2) -> Double { (self - o).length }

    public func rotated(by a: Double) -> Vec2 {
        let c = cos(a), s = sin(a)
        return Vec2(x * c - y * s, x * s + y * c)
    }

    public func clampedLength(_ maxLen: Double) -> Vec2 {
        let l = length
        return l > maxLen && l > 0 ? self * (maxLen / l) : self
    }

    public static func fromAngle(_ a: Double, length: Double = 1) -> Vec2 {
        Vec2(cos(a) * length, sin(a) * length)
    }

    public func lerp(to o: Vec2, _ t: Double) -> Vec2 { self + (o - self) * t }
}

public struct Rect: Hashable, Codable, Sendable {
    public var origin: Vec2
    public var size: Vec2

    public init(x: Double, y: Double, width: Double, height: Double) {
        origin = Vec2(x, y); size = Vec2(width, height)
    }

    public var minX: Double { origin.x }
    public var minY: Double { origin.y }
    public var maxX: Double { origin.x + size.x }
    public var maxY: Double { origin.y + size.y }
    public var width: Double { size.x }
    public var height: Double { size.y }
    public var center: Vec2 { Vec2(origin.x + size.x / 2, origin.y + size.y / 2) }
    public var area: Double { max(0, size.x) * max(0, size.y) }

    public func contains(_ p: Vec2) -> Bool {
        p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY
    }

    public func insetBy(_ d: Double) -> Rect {
        Rect(x: minX + d, y: minY + d, width: max(0, width - 2 * d), height: max(0, height - 2 * d))
    }

    public func intersects(_ o: Rect) -> Bool {
        minX < o.maxX && maxX > o.minX && minY < o.maxY && maxY > o.minY
    }

    public func clamp(_ p: Vec2) -> Vec2 {
        Vec2(min(max(p.x, minX), maxX), min(max(p.y, minY), maxY))
    }

    /// Distance from point to rect (0 if inside).
    public func distance(to p: Vec2) -> Double {
        let dx = max(minX - p.x, 0, p.x - maxX)
        let dy = max(minY - p.y, 0, p.y - maxY)
        return (dx * dx + dy * dy).squareRoot()
    }
}

public extension Double {
    func clamped(_ lo: Double, _ hi: Double) -> Double { Swift.min(Swift.max(self, lo), hi) }
    var clamped01: Double { clamped(0, 1) }
}

/// Wraps angle into (-pi, pi].
@inlinable public func wrapAngle(_ a: Double) -> Double {
    var r = a.truncatingRemainder(dividingBy: 2 * .pi)
    if r > .pi { r -= 2 * .pi }
    if r <= -.pi { r += 2 * .pi }
    return r
}

@inlinable public func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

/// Frame-rate independent exponential approach.
@inlinable public func damp(_ current: Double, _ target: Double, rate: Double, dt: Double) -> Double {
    lerp(current, target, 1 - exp(-rate * dt))
}

@inlinable public func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let t = ((x - e0) / (e1 - e0)).clamped01
    return t * t * (3 - 2 * t)
}

/// Distance from point p to segment ab.
public func distanceToSegment(_ p: Vec2, _ a: Vec2, _ b: Vec2) -> Double {
    let ab = b - a
    let l2 = ab.lengthSquared
    if l2 < 1e-12 { return p.distance(to: a) }
    let t = ((p - a).dot(ab) / l2).clamped01
    return p.distance(to: a + ab * t)
}

/// True if segments p1p2 and q1q2 intersect.
public func segmentsIntersect(_ p1: Vec2, _ p2: Vec2, _ q1: Vec2, _ q2: Vec2) -> Bool {
    let r = p2 - p1, s = q2 - q1
    let denom = r.cross(s)
    if abs(denom) < 1e-12 { return false }
    let t = (q1 - p1).cross(s) / denom
    let u = (q1 - p1).cross(r) / denom
    return t >= 0 && t <= 1 && u >= 0 && u <= 1
}
