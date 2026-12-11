import Foundation

/// Meteorological seasons (northern hemisphere).
public enum Season: String, CaseIterable, Sendable {
    case spring, summer, autumn, winter

    public static func of(_ date: Date) -> Season {
        switch Calendar.current.component(.month, from: date) {
        case 3...5: return .spring
        case 6...8: return .summer
        case 9...11: return .autumn
        default: return .winter
        }
    }

    /// How busy the insects are.
    public var insectActivity: Double {
        switch self {
        case .spring: return 1.0
        case .summer: return 1.25
        case .autumn: return 0.85
        case .winter: return 0.7
        }
    }

    public var localizedName: String {
        switch self {
        case .spring: return tr("Primavera", "Spring")
        case .summer: return tr("Estate", "Summer")
        case .autumn: return tr("Autunno", "Autumn")
        case .winter: return tr("Inverno", "Winter")
        }
    }

    public var symbol: String {
        switch self {
        case .spring: return "camera.macro"
        case .summer: return "sun.max"
        case .autumn: return "leaf"
        case .winter: return "snowflake"
        }
    }
}

public enum Moon {
    /// 0 = new moon, 0.5 = full moon.
    public static func phase(_ date: Date) -> Double {
        let synodic = 29.530588853 * 86_400
        let reference = Date(timeIntervalSince1970: 947_182_440)       // new moon, 6 Jan 2000 18:14 UTC
        let x = date.timeIntervalSince(reference).truncatingRemainder(dividingBy: synodic) / synodic
        return x < 0 ? x + 1 : x
    }

    /// Within about a day and a half of full moon.
    public static func isFull(_ date: Date) -> Bool { abs(phase(date) - 0.5) < 0.05 }
}
