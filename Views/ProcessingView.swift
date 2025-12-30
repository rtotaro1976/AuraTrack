import SwiftUI

struct ProcessingView: View {
    @EnvironmentObject var session: CaptureSession
    
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.4)
            
            Text("Processing photos…")
                .font(.headline)
            
            Text("Preparing analysis and organizing your session.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Button("Continue") {
                session.currentStage = .results
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 12)
        }
        .padding()
        .onAppear {
            // If you had logic here for legacy `.captureFront`, remove it.
            // Processing should simply advance to results once analysis finishes.
        }
    }
}
