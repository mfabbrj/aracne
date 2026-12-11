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
        case .idle: return tr("Immobile", "Still")
        case .walking: return tr("Cammina", "Walking")
        case .exploring: return tr("Esplora", "Exploring")
        case .watchingCursor: return tr("Osserva il cursore", "Watching the cursor")
        case .chasingCursor: return tr("Insegue il cursore", "Chasing the cursor")
        case .hunting: return tr("Caccia", "Hunting")
        case .attacking: return tr("Attacca", "Attacking")
        case .eating: return tr("Mangia", "Eating")
        case .resting: return tr("Riposa", "Resting")
        case .sleeping: return tr("Dorme", "Sleeping")
        case .buildingWeb: return tr("Tesse la ragnatela", "Weaving its web")
        case .climbingWeb: return tr("Si arrampica sulla tela", "Climbing the web")
        case .hanging: return tr("Appeso a un filo", "Hanging from a thread")
        case .grooming: return tr("Si pulisce", "Grooming")
        case .startled: return tr("Spaventato", "Startled")
        case .escaping: return tr("Fugge", "Fleeing")
        case .molting: return tr("Muta", "Molting")
        case .held: return tr("In mano", "Being held")
        case .falling: return tr("Cade", "Falling")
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
