import Foundation

enum TripodSetupState: Equatable {
    case searchingFloor
    case floorFoundUnstable
    case floorLocked
    case heightAdjustment        // NEW: Focus only on height
    case heightLocked            // NEW: Height confirmed
    case levelingPhone           // NEW: Focus only on leveling
    case confirmHold
    case ready
    case fallbackManual
    
    var title: String {
        switch self {
        case .searchingFloor:
            return "Looking for Floor"
        case .floorFoundUnstable:
            return "Hold Still"
        case .floorLocked:
            return "Floor Locked"
        case .heightAdjustment:
            return "Adjust Height"
        case .heightLocked:
            return "Height Perfect"
        case .levelingPhone:
            return "Level Phone"
        case .confirmHold:
            return "Hold Steady"
        case .ready:
            return "Ready!"
        case .fallbackManual:
            return "Manual Setup"
        }
    }
    
    var instruction: String {
        switch self {
        case .searchingFloor:
            return "Tilt phone down to show the floor"
        case .floorFoundUnstable:
            return "Hold still while we lock onto the floor"
        case .floorLocked:
            return "Floor detected successfully"
        case .heightAdjustment:
            return "Move phone to the target height"
        case .heightLocked:
            return "Height is perfect! Now level the phone"
        case .levelingPhone:
            return "Keep phone upright and level"
        case .confirmHold:
            return "Perfect! Hold for 2 seconds"
        case .ready:
            return "All checks passed"
        case .fallbackManual:
            return "Enter height manually"
        }
    }
    
    var icon: String {
        switch self {
        case .searchingFloor:
            return "viewfinder"
        case .floorFoundUnstable:
            return "timer"
        case .floorLocked:
            return "checkmark.circle"
        case .heightAdjustment:
            return "arrow.up.arrow.down"
        case .heightLocked:
            return "checkmark.circle.fill"
        case .levelingPhone:
            return "level"
        case .confirmHold:
            return "hand.raised.fill"
        case .ready:
            return "checkmark.circle.fill"
        case .fallbackManual:
            return "keyboard"
        }
    }
    
    var color: String {
        switch self {
        case .searchingFloor, .floorFoundUnstable:
            return "orange"
        case .floorLocked, .heightLocked, .ready:
            return "green"
        case .heightAdjustment, .levelingPhone, .confirmHold:
            return "blue"
        case .fallbackManual:
            return "gray"
        }
    }
    
    var showHeightUI: Bool {
        switch self {
        case .heightAdjustment, .heightLocked, .levelingPhone, .confirmHold, .ready:
            return true
        default:
            return false
        }
    }
    
    var showLevelUI: Bool {
        switch self {
        case .levelingPhone, .confirmHold, .ready:
            return true
        default:
            return false
        }
    }
}
