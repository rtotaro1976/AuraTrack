import SwiftUI

struct PoseGuideOverlay: View {
    let stage: CaptureStage
    
    var body: some View {
        VStack {
            Spacer()
            
            Text(overlayText)
                .font(.headline)
                .foregroundColor(.white)
                .padding(10)
                .background(Color.black.opacity(0.55))
                .cornerRadius(12)
            
            Spacer()
        }
        .padding()
    }
    
    private var overlayText: String {
        switch stage {
        case .bodyFrontAFrame:
            return "A-frame: arms slightly away from torso"
        case .bodySideHandsBehindHeadRight:
            return "Right side • hands behind head"
        case .bodyBackAFrame:
            return "Back view • A-frame"
        case .faceFront:
            return "Face front • head level"
        case .faceProfileRight:
            return "Profile right • chin neutral"
        case .hairlineFront:
            return "Hairline • tilt head down slightly"
        case .hairCrown:
            return "Crown • tilt head forward"
        default:
            return ""
        }
    }
}
