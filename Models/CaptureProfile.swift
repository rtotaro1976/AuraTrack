import Foundation
import CoreGraphics

/// Single source of truth per shot type.
/// Keeps behavior consistent across UI, prompts, gating, processing.
struct CaptureProfile: Codable {
    let stage: CaptureStage
    
    // Camera constraints
    let requireRearCamera: Bool
    let require1xLens: Bool
    let requirePortrait: Bool
    
    // Pose requirements
    let requireAFrame: Bool
    let requireHandsBehindHead: Bool
    let requireRightSideOnly: Bool
    
    // Gating thresholds
    let stabilityHoldSeconds: TimeInterval
    let maxTiltDegrees: Double
    let targetFrameOccupancy: ClosedRange<Double> // 0–1 (rough)
    let allowAutoCapture: Bool
    
    // Output normalization
    let outputAspect: CGFloat          // e.g., 3/4 for body, 1 for face
    let outputLongEdgePx: CGFloat      // e.g., 2000 body, 1024 face
    let allowBackgroundBlur: Bool      // Face/hair only
}
