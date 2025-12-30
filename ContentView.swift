import SwiftUI

struct ContentView: View {
    @EnvironmentObject var session: CaptureSession
    @StateObject private var permissionsManager = PermissionsManager()
    
    var body: some View {
        Group {
            if !permissionsManager.allPermissionsGranted {
                PermissionsView()
                    .environmentObject(permissionsManager)
            } else {
                switch session.currentStage {
                case .onboarding:
                    OnboardingView()
                    
                case .tripodSetup:
                    TripodSetupView()
                    
                    // ✅ If an old code path sets .calibration, don't crash—just move to first capture.
                case .calibration:
                    PreparingCameraView()
                    
                case .bodyFrontAFrame,
                        .bodySideHandsBehindHeadRight,
                        .bodyBackAFrame,
                        .faceFront,
                        .faceProfileRight,
                        .hairlineFront,
                        .hairCrown:
                    CaptureView()
                    
                case .processing:
                    ProcessingView()
                    
                case .results:
                    ResultsView()
                }
            }
        }
        .onAppear { permissionsManager.checkAllPermissions() }
    }
}

private struct PreparingCameraView: View {
    @EnvironmentObject var session: CaptureSession
    
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Preparing camera…")
                .font(.headline)
        }
        .onAppear {
            // Small delay helps avoid ARKit/AVCapture camera contention.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                session.currentStage = .bodyFrontAFrame
            }
        }
    }
}
