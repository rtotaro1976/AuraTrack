import Foundation

enum CaptureStage: String, CaseIterable, Codable {
    case onboarding
    case tripodSetup
    case calibration
    
    // Body (rear camera, 1×)
    case bodyFrontAFrame
    case bodySideHandsBehindHeadRight
    case bodyBackAFrame
    
    // Face & hair (rear camera, user steps closer)
    case faceFront
    case faceProfileRight
    case hairlineFront
    case hairCrown
    
    case processing
    case results
    
    var isBodyStage: Bool {
        switch self {
        case .bodyFrontAFrame, .bodySideHandsBehindHeadRight, .bodyBackAFrame:
            return true
        default:
            return false
        }
    }
    
    var isFaceHairStage: Bool {
        switch self {
        case .faceFront, .faceProfileRight, .hairlineFront, .hairCrown:
            return true
        default:
            return false
        }
    }
}
