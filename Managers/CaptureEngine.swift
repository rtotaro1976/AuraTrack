import Foundation
import AVFoundation
import UIKit

@MainActor
final class CaptureEngine: ObservableObject {
    
    enum State: Equatable {
        case idle
        case aligning(message: String)
        case locked(message: String)
        case countdown(Int)
        case capturing
        case processing(message: String)
        case failed(reason: String)
    }
    
    @Published var state: State = .idle
    @Published var readinessMessage: String = ""
    @Published var canAutoCapture: Bool = false
    @Published var lastQualityReasons: [String] = []
    
    private let camera: CameraManager
    private let pose: PoseDetectionManager
    private let leveling: DeviceLevelingManager
    private let prompts: PromptManager
    
    private var stabilityStart: Date?
    
    init(camera: CameraManager,
         pose: PoseDetectionManager,
         leveling: DeviceLevelingManager,
         prompts: PromptManager) {
        self.camera = camera
        self.pose = pose
        self.leveling = leveling
        self.prompts = prompts
    }
    
    func start(stage: CaptureStage) {
        let profile = CaptureProfileLibrary.profile(for: stage)
        state = .aligning(message: instruction(for: stage))
        
        prompts.speak(instruction(for: stage), priority: .guidance, force: true)
        
        canAutoCapture = profile.allowAutoCapture
        lastQualityReasons = []
        stabilityStart = nil
    }
    
    func stop() {
        stabilityStart = nil
        state = .idle
    }
    
    /// Call this from a 10Hz loop in the capture view.
    func tick(stage: CaptureStage, frameOccupancy: Double) async -> Bool {
        let profile = CaptureProfileLibrary.profile(for: stage)
        
        // 1) Hard gates
        let tilt = max(abs(leveling.pitch), abs(leveling.roll))
        let isLevelEnough = tilt <= profile.maxTiltDegrees
        let isPoseValid = pose.isPoseValid
        let inFrameRange = profile.targetFrameOccupancy.contains(frameOccupancy)
        
        // 2) Prompt priorities / state updates
        if !inFrameRange {
            let msg = frameOccupancy < profile.targetFrameOccupancy.lowerBound ? "Step closer." : "Step back slightly."
            readinessMessage = msg
            prompts.speak(msg, priority: .guidance)
            resetStability()
            state = .aligning(message: msg)
            return false
        }
        
        if !isLevelEnough {
            readinessMessage = "Level the phone."
            prompts.speak("Level the phone.", priority: .guidance)
            resetStability()
            state = .aligning(message: readinessMessage)
            return false
        }
        
        if !isPoseValid {
            readinessMessage = pose.validationMessage.isEmpty ? "Adjust your pose." : pose.validationMessage
            prompts.speak(readinessMessage, priority: .guidance)
            resetStability()
            state = .aligning(message: readinessMessage)
            return false
        }
        
        // 3) Stability hold
        if stabilityStart == nil {
            stabilityStart = Date()
            state = .locked(message: "Hold still.")
            prompts.speak("Hold still.", priority: .confirm)
            return false
        }
        
        let held = Date().timeIntervalSince(stabilityStart!)
        if held >= profile.stabilityHoldSeconds && profile.allowAutoCapture {
            // 4) Countdown then capture
            await beginCountdown()
            state = .capturing
            return true
        }
        
        return false
    }
    
    func requestRetake() {
        prompts.speak("Retaking.", priority: .confirm, force: true)
        resetStability()
        state = .aligning(message: "Retake. Get ready.")
    }
    
    // MARK: - Countdown (Swift 6 safe)
    
    private func beginCountdown() async {
        state = .countdown(2)
        prompts.speak("Two.", priority: .confirm, force: true)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        
        state = .countdown(1)
        prompts.speak("One.", priority: .confirm, force: true)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
    }
    
    /// Call this from the view right after state becomes `.capturing`.
    func capture(stage: CaptureStage, session: CaptureSession) async {
        guard let profileUser = session.userProfile else {
            state = .failed(reason: "Missing user profile.")
            return
        }
        
        state = .processing(message: "Capturing.")
        prompts.hapticSuccess()
        
        // Lock exposure/WB once we’re stable (consistency)
        camera.lockExposureAndWhiteBalance()
        
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            camera.capturePhoto { [weak self] result in
                guard let self else { cont.resume(); return }
                Task { @MainActor in
                    switch result {
                    case .success((let image, let cameraMetadata)):
                        
                        let tilt = max(abs(self.leveling.pitch), abs(self.leveling.roll))
                        let profile = CaptureProfileLibrary.profile(for: stage)
                        
                        let quality = QualityEvaluator.evaluate(
                            image: image,
                            tiltDegrees: tilt,
                            maxTilt: profile.maxTiltDegrees
                        )
                        
                        if !quality.isAcceptable {
                            self.lastQualityReasons = quality.reasons
                            self.prompts.hapticWarning()
                            self.prompts.speak(quality.reasons.first ?? "Let’s retake.", priority: .guidance, force: true)
                            self.resetStability()
                            self.state = .aligning(message: "Retake required.")
                            cont.resume()
                            return
                        }
                        
                        let normalized = await ImageNormalizer.normalize(
                            image: image,
                            profile: profile,
                            rollDegrees: self.leveling.roll
                        )
                        
                        let meta = PhotoMetadata(
                            pitch: self.leveling.pitch,
                            roll: self.leveling.roll,
                            yaw: self.leveling.yaw,
                            focalLength: cameraMetadata.focalLength,
                            iso: cameraMetadata.iso,
                            exposureTime: cameraMetadata.exposureTime,
                            aperture: cameraMetadata.aperture,
                            userHeight: profileUser.heightInches,
                            deviceHeight: session.setupBaseline?.measuredLensHeightInches ?? profileUser.targetLensHeightInches,
                            distanceToSubject: 0,
                            lightingValue: cameraMetadata.lightingValue,
                            timestamp: Date(),
                            captureStage: stage.rawValue,
                            frameOccupancy: self.pose.frameOccupancy
                        )
                        
                        session.capturedPhotos[stage] = CapturedPhoto(image: normalized.image, metadata: meta, timestamp: Date())
                        self.prompts.speak("Captured.", priority: .confirm, force: true)
                        self.state = .locked(message: "Captured.")
                        self.resetStability()
                        cont.resume()
                        
                    case .failure:
                        self.prompts.hapticError()
                        self.state = .failed(reason: "Capture failed. Please try again.")
                        cont.resume()
                    }
                }
            }
        }
        
        camera.unlockExposureAndWhiteBalance()
    }
    
    private func resetStability() {
        stabilityStart = nil
    }
    
    private func instruction(for stage: CaptureStage) -> String {
        switch stage {
        case .bodyFrontAFrame:
            return "Body front. Stand in an A-frame pose. Arms slightly away. Hold still."
        case .bodySideHandsBehindHeadRight:
            return "Body side. Turn to your right. Hands behind your head. Hold still."
        case .bodyBackAFrame:
            return "Body back. Turn around. A-frame pose. Hold still."
        case .faceFront:
            return "Face front. Step closer. Head level. Hold still."
        case .faceProfileRight:
            return "Face profile right. Turn your head right. Hold still."
        case .hairlineFront:
            return "Hairline. Step closer. Tilt your head slightly down."
        case .hairCrown:
            return "Crown. Tilt your head forward. Hold still."
        default:
            return "Get ready."
        }
    }
}
