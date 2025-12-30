import Foundation
import CoreGraphics

enum CaptureProfileLibrary {
    static func profile(for stage: CaptureStage) -> CaptureProfile {
        switch stage {
        case .bodyFrontAFrame:
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: true,
                requireHandsBehindHead: false,
                requireRightSideOnly: false,
                stabilityHoldSeconds: 1.8,
                maxTiltDegrees: 1.5,
                targetFrameOccupancy: 0.68...0.80,
                allowAutoCapture: true,
                outputAspect: 3.0/4.0,
                outputLongEdgePx: 2000,
                allowBackgroundBlur: false
            )
            
        case .bodySideHandsBehindHeadRight:
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: false,
                requireHandsBehindHead: true,
                requireRightSideOnly: true,
                stabilityHoldSeconds: 1.8,
                maxTiltDegrees: 1.5,
                targetFrameOccupancy: 0.68...0.80,
                allowAutoCapture: true,
                outputAspect: 3.0/4.0,
                outputLongEdgePx: 2000,
                allowBackgroundBlur: false
            )
            
        case .bodyBackAFrame:
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: true,
                requireHandsBehindHead: false,
                requireRightSideOnly: false,
                stabilityHoldSeconds: 1.8,
                maxTiltDegrees: 1.5,
                targetFrameOccupancy: 0.68...0.80,
                allowAutoCapture: true,
                outputAspect: 3.0/4.0,
                outputLongEdgePx: 2000,
                allowBackgroundBlur: false
            )
            
        case .faceFront:
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: false,
                requireHandsBehindHead: false,
                requireRightSideOnly: false,
                stabilityHoldSeconds: 1.3,
                maxTiltDegrees: 1.5,
                targetFrameOccupancy: 0.45...0.65,
                allowAutoCapture: true,
                outputAspect: 1.0,
                outputLongEdgePx: 1024,
                allowBackgroundBlur: true
            )
            
        case .faceProfileRight:
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: false,
                requireHandsBehindHead: false,
                requireRightSideOnly: true,
                stabilityHoldSeconds: 1.3,
                maxTiltDegrees: 1.5,
                targetFrameOccupancy: 0.45...0.65,
                allowAutoCapture: true,
                outputAspect: 1.0,
                outputLongEdgePx: 1024,
                allowBackgroundBlur: true
            )
            
        case .hairlineFront, .hairCrown:
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: false,
                requireHandsBehindHead: false,
                requireRightSideOnly: false,
                stabilityHoldSeconds: 1.2,
                maxTiltDegrees: 1.5,
                targetFrameOccupancy: 0.40...0.70,
                allowAutoCapture: true,
                outputAspect: 1.0,
                outputLongEdgePx: 1024,
                allowBackgroundBlur: true
            )
            
        default:
            // Non-capture stages
            return CaptureProfile(
                stage: stage,
                requireRearCamera: true,
                require1xLens: true,
                requirePortrait: true,
                requireAFrame: false,
                requireHandsBehindHead: false,
                requireRightSideOnly: false,
                stabilityHoldSeconds: 1.5,
                maxTiltDegrees: 2.0,
                targetFrameOccupancy: 0.0...1.0,
                allowAutoCapture: false,
                outputAspect: 3.0/4.0,
                outputLongEdgePx: 2000,
                allowBackgroundBlur: false
            )
        }
    }
}
