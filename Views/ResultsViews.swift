import SwiftUI

struct ResultsView: View {
    @EnvironmentObject var session: CaptureSession
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Results")
                    .font(.largeTitle).bold()
                
                let ordered = CaptureSession.stageOrder.filter { $0.isBodyStage || $0.isFaceHairStage }
                
                ForEach(ordered, id: \.self) { stage in
                    if let photo = session.capturedPhotos[stage] {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(stageTitle(stage))
                                .font(.headline)
                            
                            Image(uiImage: photo.image)
                                .resizable()
                                .scaledToFit()
                                .cornerRadius(12)
                            
                            Text(photo.metadata.captureStage)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                Button("Start New Session") {
                    session.resetForWeeklySession()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 20)
            }
            .padding()
        }
    }
    
    private func stageTitle(_ stage: CaptureStage) -> String {
        switch stage {
        case .bodyFrontAFrame: return "Body Front"
        case .bodySideHandsBehindHeadRight: return "Body Side (Right)"
        case .bodyBackAFrame: return "Body Back"
        case .faceFront: return "Face Front"
        case .faceProfileRight: return "Face Profile (Right)"
        case .hairlineFront: return "Hairline"
        case .hairCrown: return "Crown"
        default: return stage.rawValue
        }
    }
}
