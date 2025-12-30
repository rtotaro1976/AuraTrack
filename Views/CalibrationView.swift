import SwiftUI

struct CalibrationView: View {
    @EnvironmentObject var session: CaptureSession
    
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Preparing camera…")
                .font(.headline)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                session.currentStage = .bodyFrontAFrame
            }
        }
    }
}
