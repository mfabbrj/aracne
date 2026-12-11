import Foundation

/// Every behavioral state the spider can be in.
public enum BehaviorState: String, Codable, CaseIterable, Sendable {
    case idle
    case walking
    case exploring
    case watchingCursor
    case chasingCursor
    case hunting
    case attacking
    case eating
    case resting
    case sleeping
    case buildingWeb
    case climbingWeb
    case hanging
    case grooming
    case startled
    case escaping
    case molting
    // User-driven physical states.
    case held
    case falling

    /// Higher tiers pre-empt lower ones regardless of utility score.
    public var tier: Int {
        switch self {
        case .held, .falling: return 4
        case .startled, .escaping: return 3
        case .molting, .attacking, .eating, .hanging: return 2
        default: return 1
        }
    }

    /// States that run to completion and cannot be replaced by an equal-tier drive.
    public var isCommitted: Bool {
        switch self {
        case .molting, .attacking, .eating, .held, .falling, .startled, .hanging: return true
        default: return false
        }
    }

    public var localizedName: String {
        switch self {
        case .idle: return "Immobile"
        case .walking: return "Cammina"
        case .exploring: return "Esplora"
        case .watchingCursor: return "Osserva il cursore"
        case .chasingCursor: return "Insegue il cursore"
        case .hunting: return "Caccia"
        case .attacking: return "Attacca"
        case .eating: return "Mangia"
        case .resting: return "Riposa"
        case .sleeping: return "Dorme"
        case .buildingWeb: return "Tesse la ragnatela"
        case .climbingWeb: return "Si arrampica sulla tela"
        case .hanging: return "Appeso a un filo"
        case .grooming: return "Si pulisce"
        case .startled: return "Spaventato"
        case .escaping: return "Fugge"
        case .molting: return "Muta"
        case .held: return "In mano"
        case .falling: return "Cade"
        }
    }

    /// Whether this state counts as "active" for activity statistics.
    public var isActive: Bool {
        switch self {
        case .resting, .sleeping, .idle, .held, .molting: return false
        default: return true
        }
    }
}
