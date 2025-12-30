import SwiftUI
import Foundation

final class CaptureSession: ObservableObject {
    @Published var currentStage: CaptureStage = .onboarding
    @Published var userProfile: UserProfile?
    @Published var capturedPhotos: [CaptureStage: CapturedPhoto] = [:]
    @Published var isProcessing = false
    
    /// Baseline setup for drift warnings (lens height, pitch/roll, etc.)
    @Published var setupBaseline: SetupBaseline?
    
    /// ✅ Canonical stage order (calibration/final check removed)
    static let stageOrder: [CaptureStage] = [
        .onboarding,
        .tripodSetup,
        
            .bodyFrontAFrame,
        .bodySideHandsBehindHeadRight,
        .bodyBackAFrame,
        
            .faceFront,
        .faceProfileRight,
        .hairlineFront,
        .hairCrown,
        
            .processing,
        .results
    ]
    
    func nextStage() {
        guard let idx = Self.stageOrder.firstIndex(of: currentStage) else {
            // If something sets an unexpected stage (like .calibration), recover.
            currentStage = .tripodSetup
            return
        }
        
        let nextIdx = idx + 1
        guard nextIdx < Self.stageOrder.count else { return }
        currentStage = Self.stageOrder[nextIdx]
    }
    
    func previousStage() {
        guard let idx = Self.stageOrder.firstIndex(of: currentStage) else {
            currentStage = .tripodSetup
            return
        }
        
        let prevIdx = idx - 1
        guard prevIdx >= 0 else { return }
        currentStage = Self.stageOrder[prevIdx]
    }
    
    func resetForWeeklySession() {
        capturedPhotos.removeAll()
        isProcessing = false
        currentStage = .bodyFrontAFrame
    }
    
    func retakeCurrentStage() {
        capturedPhotos[currentStage] = nil
    }
}

struct CapturedPhoto: Identifiable {
    let id = UUID()
    let image: UIImage
    let metadata: PhotoMetadata
    let timestamp: Date
}

struct SetupBaseline: Codable {
    let targetLensHeightInches: Double
    let measuredLensHeightInches: Double
    let pitch: Double
    let roll: Double
    let createdAt: Date
}
