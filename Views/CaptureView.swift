import SwiftUI
import AVFoundation

struct CaptureView: View {
    @EnvironmentObject var session: CaptureSession
    
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var poseManager = PoseDetectionManager()
    @StateObject private var levelingManager = DeviceLevelingManager()
    @StateObject private var promptManager = PromptManager()
    
    @StateObject private var engineHolder = EngineHolder()
    
    @State private var videoCaptureDelegate: VideoCaptureDelegate?
    @State private var tickTimer: Timer?
    
    final class EngineHolder: ObservableObject {
        @Published var engine: CaptureEngine? = nil
    }
    
    var body: some View {
        ZStack {
            CameraPreviewRepresentable(cameraManager: cameraManager)
                .ignoresSafeArea()
            
            VStack {
                header
                Spacer()
                statusCard
                Spacer()
                controls
            }
            .padding(.top, 50)
            .padding(.bottom, 30)
            .padding(.horizontal, 16)
        }
        .onAppear { setup() }
        .onDisappear { cleanup() }
    }
    
    private var header: some View {
        VStack(spacing: 6) {
            Text(title(for: session.currentStage))
                .font(.title2).bold()
                .foregroundColor(.white)
            
            Text(instruction(for: session.currentStage))
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.9))
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(Color.black.opacity(0.65))
        .cornerRadius(12)
    }
    
    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(poseManager.validationMessage.isEmpty ? " " : poseManager.validationMessage)
                .font(.headline)
                .foregroundColor(poseManager.isPoseValid ? .green : .white)
            
            if let engine = engineHolder.engine {
                switch engine.state {
                case .aligning(let msg):
                    Text(msg).foregroundColor(.white.opacity(0.9))
                case .locked(let msg):
                    Text(msg).foregroundColor(.green)
                case .countdown(let n):
                    Text("Capturing in \(n)…").font(.title3).bold().foregroundColor(.yellow)
                case .capturing:
                    Text("Capturing…").foregroundColor(.yellow)
                case .processing(let msg):
                    Text(msg).foregroundColor(.white.opacity(0.9))
                case .failed(let reason):
                    Text(reason).foregroundColor(.red)
                case .idle:
                    Text(" ").foregroundColor(.white)
                }
                
                if !engine.lastQualityReasons.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(engine.lastQualityReasons, id: \.self) { r in
                            Text("• \(r)").font(.caption).foregroundColor(.orange)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color.black.opacity(0.65))
        .cornerRadius(12)
    }
    
    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                session.retakeCurrentStage()
                engineHolder.engine?.requestRetake()
            } label: {
                Text("Retake")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.gray.opacity(0.8))
                    .cornerRadius(12)
            }
            
            Button {
                session.nextStage()
                if isCaptureStage(session.currentStage) {
                    engineHolder.engine?.start(stage: session.currentStage)
                }
            } label: {
                Text("Skip")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.gray.opacity(0.45))
                    .cornerRadius(12)
            }
        }
    }
    
    private func setup() {
        let delegate = VideoCaptureDelegate(poseManager: poseManager)
        self.videoCaptureDelegate = delegate
        cameraManager.setVideoDelegate(delegate)
        
        cameraManager.startSession()
        levelingManager.startMonitoring()
        
        poseManager.setStage(session.currentStage)
        
        let engine = CaptureEngine(camera: cameraManager, pose: poseManager, leveling: levelingManager, prompts: promptManager)
        engineHolder.engine = engine
        engine.start(stage: session.currentStage)
        
        // ✅ Keep all ticking + session mutations on MainActor
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            Task { @MainActor in
                await tick()
            }
        }
    }
    
    private func cleanup() {
        tickTimer?.invalidate()
        tickTimer = nil
        
        engineHolder.engine?.stop()
        cameraManager.stopSession()
        levelingManager.stopMonitoring()
    }
    
    @MainActor
    private func tick() async {
        guard let engine = engineHolder.engine else { return }
        
        poseManager.setStage(session.currentStage)
        
        _ = await engine.tick(stage: session.currentStage, frameOccupancy: poseManager.frameOccupancy)
        
        if case .capturing = engine.state {
            await engine.capture(stage: session.currentStage, session: session)
            
            if session.capturedPhotos[session.currentStage] != nil {
                session.nextStage()
                if isCaptureStage(session.currentStage) {
                    engine.start(stage: session.currentStage)
                }
            }
        }
    }
    
    private func isCaptureStage(_ stage: CaptureStage) -> Bool {
        stage.isBodyStage || stage.isFaceHairStage
    }
    
    private func title(for stage: CaptureStage) -> String {
        switch stage {
        case .bodyFrontAFrame: return "Body Front"
        case .bodySideHandsBehindHeadRight: return "Body Side (Right)"
        case .bodyBackAFrame: return "Body Back"
        case .faceFront: return "Face Front"
        case .faceProfileRight: return "Face Profile (Right)"
        case .hairlineFront: return "Hairline"
        case .hairCrown: return "Crown"
        default: return "Capture"
        }
    }
    
    private func instruction(for stage: CaptureStage) -> String {
        switch stage {
        case .bodyFrontAFrame: return "A-frame pose. Arms slightly away from torso."
        case .bodySideHandsBehindHeadRight: return "Right side to camera. Hands behind head."
        case .bodyBackAFrame: return "Back to camera. A-frame pose."
        case .faceFront: return "Step closer. Look straight ahead."
        case .faceProfileRight: return "Turn head right. Keep chin neutral."
        case .hairlineFront: return "Tilt head slightly down so hairline is visible."
        case .hairCrown: return "Tilt head forward to show crown."
        default: return ""
        }
    }
}
