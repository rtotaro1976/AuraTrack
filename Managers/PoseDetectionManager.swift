import Foundation
import AVFoundation
import Vision
import UIKit

@MainActor
final class PoseDetectionManager: ObservableObject {
    
    @Published var isPoseValid: Bool = false
    @Published var validationMessage: String = ""
    @Published var poseConfidence: Double = 0.0
    @Published var frameOccupancy: Double = 0.0
    
    private var stage: CaptureStage = .bodyFrontAFrame
    
    func setStage(_ stage: CaptureStage) {
        self.stage = stage
        self.isPoseValid = false
        self.validationMessage = ""
        self.poseConfidence = 0.0
        self.frameOccupancy = 0.0
    }
    
    private let sequenceHandler = VNSequenceRequestHandler()
    private var lastAnalysisTime = Date.distantPast
    private let minAnalysisInterval: TimeInterval = 0.12
    
    func processFrame(_ sampleBuffer: CMSampleBuffer) {
        let now = Date()
        guard now.timeIntervalSince(lastAnalysisTime) >= minAnalysisInterval else { return }
        lastAnalysisTime = now
        
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let orientation: CGImagePropertyOrientation = .right
        
        switch stage {
        case .bodyFrontAFrame, .bodyBackAFrame, .bodySideHandsBehindHeadRight:
            analyzeBody(pixelBuffer: pixelBuffer, orientation: orientation)
        case .faceFront, .faceProfileRight, .hairlineFront:
            analyzeFace(pixelBuffer: pixelBuffer, orientation: orientation)
        case .hairCrown:
            analyzeCrown(pixelBuffer: pixelBuffer, orientation: orientation)
        default:
            isPoseValid = true
            validationMessage = ""
            poseConfidence = 1.0
            frameOccupancy = 0.0
        }
    }
    
    // MARK: - Body
    
    private func analyzeBody(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) {
        let request = VNDetectHumanBodyPoseRequest()
        // ✅ Do NOT set maximumHumanCount — not available for this request in your SDK
        
        do {
            try sequenceHandler.perform([request], on: pixelBuffer, orientation: orientation)
            guard let obs = request.results?.first else {
                setInvalid("Step into frame.", conf: 0.0)
                frameOccupancy = 0.0
                return
            }
            
            let pts = try obs.recognizedPoints(.all)
            let kp = BodyKeypoints(points: pts)
            frameOccupancy = kp.estimatedHeightFraction
            
            switch stage {
            case .bodyFrontAFrame, .bodyBackAFrame:
                validateAFrame(kp)
            case .bodySideHandsBehindHeadRight:
                validateSideHandsBehindHeadRight(kp)
            default:
                setValid("Hold still.", conf: kp.confidence)
            }
            
        } catch {
            setInvalid("Camera error. Try again.", conf: 0.0)
        }
    }
    
    private func validateAFrame(_ kp: BodyKeypoints) {
        guard kp.hasUpperBody else {
            setInvalid("Make sure your full upper body is visible.", conf: kp.confidence)
            return
        }
        
        let shoulderWidth = kp.shoulderWidth
        if shoulderWidth <= 0.05 {
            setInvalid("Step back slightly.", conf: kp.confidence)
            return
        }
        
        if !kp.armsAwayFromTorso(minOffset: shoulderWidth * 0.28) {
            setInvalid("Move your arms slightly away from your body.", conf: kp.confidence)
            return
        }
        
        let shouldersLevel = abs(kp.leftShoulder.y - kp.rightShoulder.y) < 0.06
        if !shouldersLevel {
            setInvalid("Level your shoulders and stand tall.", conf: kp.confidence)
            return
        }
        
        setValid("Pose locked. Hold still.", conf: kp.confidence)
    }
    
    private func validateSideHandsBehindHeadRight(_ kp: BodyKeypoints) {
        guard kp.hasUpperBody else {
            setInvalid("Step into frame.", conf: kp.confidence)
            return
        }
        
        let shoulderXDelta = abs(kp.leftShoulder.x - kp.rightShoulder.x)
        let hipXDelta = abs(kp.leftHip.x - kp.rightHip.x)
        let isSideOn = (shoulderXDelta < 0.12 && hipXDelta < 0.14)
        
        if !isSideOn {
            setInvalid("Turn to your right side. Rotate 90 degrees.", conf: kp.confidence)
            return
        }
        
        if !kp.handsBehindHead() {
            setInvalid("Place your hands behind your head.", conf: kp.confidence)
            return
        }
        
        setValid("Pose locked. Hold still.", conf: kp.confidence)
    }
    
    // MARK: - Face / Hairline
    
    private func analyzeFace(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) {
        let faceRequest = VNDetectFaceLandmarksRequest()
        
        do {
            try sequenceHandler.perform([faceRequest], on: pixelBuffer, orientation: orientation)
            guard let face = faceRequest.results?.first else {
                setInvalid("Step closer until I say stop.", conf: 0.0)
                frameOccupancy = 0.0
                return
            }
            
            frameOccupancy = Double(face.boundingBox.height)
            
            switch stage {
            case .faceFront:
                validateFaceFront(face)
            case .faceProfileRight:
                validateFaceProfileRight(face)
            case .hairlineFront:
                validateHairline(face)
            default:
                setValid("Hold still.", conf: 0.8)
            }
            
        } catch {
            setInvalid("Camera error. Try again.", conf: 0.0)
        }
    }
    
    private func validateFaceFront(_ face: VNFaceObservation) {
        let bb = face.boundingBox
        
        if bb.height < 0.28 { setInvalid("Step closer.", conf: 0.4); return }
        if bb.height > 0.72 { setInvalid("Step back slightly.", conf: 0.4); return }
        
        if abs(bb.midX - 0.5) > 0.18 {
            setInvalid("Center your face in the frame.", conf: 0.6)
            return
        }
        
        if let lm = face.landmarks {
            let hasLeftEye = (lm.leftEye?.pointCount ?? 0) > 0
            let hasRightEye = (lm.rightEye?.pointCount ?? 0) > 0
            if !(hasLeftEye && hasRightEye) {
                setInvalid("Look straight ahead.", conf: 0.65)
                return
            }
        }
        
        setValid("Face locked. Hold still.", conf: 0.9)
    }
    
    private func validateFaceProfileRight(_ face: VNFaceObservation) {
        let bb = face.boundingBox
        
        if bb.height < 0.26 { setInvalid("Step closer.", conf: 0.4); return }
        if bb.height > 0.70 { setInvalid("Step back slightly.", conf: 0.4); return }
        
        guard let lm = face.landmarks else {
            setInvalid("Turn your head to the right.", conf: 0.5)
            return
        }
        
        let leftEyeCount = lm.leftEye?.pointCount ?? 0
        let rightEyeCount = lm.rightEye?.pointCount ?? 0
        
        let looksRight = (leftEyeCount > 0 && rightEyeCount == 0) || (leftEyeCount > rightEyeCount + 8)
        if !looksRight {
            setInvalid("Turn your head to the right.", conf: 0.7)
            return
        }
        
        setValid("Profile locked. Hold still.", conf: 0.85)
    }
    
    private func validateHairline(_ face: VNFaceObservation) {
        let bb = face.boundingBox
        
        if bb.height < 0.24 {
            setInvalid("Step closer.", conf: 0.4)
            return
        }
        
        if bb.midY > 0.55 {
            setInvalid("Tilt your head slightly down.", conf: 0.6)
            return
        }
        
        if abs(bb.midX - 0.5) > 0.20 {
            setInvalid("Center your head in the frame.", conf: 0.6)
            return
        }
        
        setValid("Hairline locked. Hold still.", conf: 0.8)
    }
    
    // MARK: - Crown
    
    private func analyzeCrown(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) {
        let bodyReq = VNDetectHumanBodyPoseRequest()
        
        do {
            try sequenceHandler.perform([bodyReq], on: pixelBuffer, orientation: orientation)
            
            if let obs = bodyReq.results?.first {
                let pts = try obs.recognizedPoints(.all)
                let kp = BodyKeypoints(points: pts)
                frameOccupancy = kp.estimatedHeightFraction
                
                if kp.headIsHighInFrame {
                    setValid("Crown locked. Hold still.", conf: kp.confidence)
                } else {
                    setInvalid("Tilt your head forward to show the crown.", conf: kp.confidence)
                }
                return
            }
            
            let faceReq = VNDetectFaceRectanglesRequest()
            try sequenceHandler.perform([faceReq], on: pixelBuffer, orientation: orientation)
            if let face = faceReq.results?.first {
                frameOccupancy = Double(face.boundingBox.height)
                setInvalid("Tilt your head forward more.", conf: 0.6)
            } else {
                setInvalid("Step closer and tilt your head forward.", conf: 0.4)
            }
            
        } catch {
            setInvalid("Camera error. Try again.", conf: 0.0)
        }
    }
    
    private func setValid(_ message: String, conf: Double) {
        isPoseValid = true
        validationMessage = message
        poseConfidence = min(1.0, max(0.0, conf))
    }
    
    private func setInvalid(_ message: String, conf: Double) {
        isPoseValid = false
        validationMessage = message
        poseConfidence = min(1.0, max(0.0, conf))
    }
}

private struct BodyKeypoints {
    let leftShoulder: CGPoint
    let rightShoulder: CGPoint
    let leftElbow: CGPoint
    let rightElbow: CGPoint
    let leftWrist: CGPoint
    let rightWrist: CGPoint
    let leftHip: CGPoint
    let rightHip: CGPoint
    let leftAnkle: CGPoint
    let rightAnkle: CGPoint
    let nose: CGPoint
    let confidence: Double
    
    init(points: [VNHumanBodyPoseObservation.JointName : VNRecognizedPoint]) {
        func p(_ name: VNHumanBodyPoseObservation.JointName) -> CGPoint {
            points[name]?.location ?? CGPoint(x: 0.5, y: 0.5)
        }
        func c(_ name: VNHumanBodyPoseObservation.JointName) -> Double {
            Double(points[name]?.confidence ?? 0)
        }
        
        leftShoulder = p(.leftShoulder)
        rightShoulder = p(.rightShoulder)
        leftElbow = p(.leftElbow)
        rightElbow = p(.rightElbow)
        leftWrist = p(.leftWrist)
        rightWrist = p(.rightWrist)
        leftHip = p(.leftHip)
        rightHip = p(.rightHip)
        leftAnkle = p(.leftAnkle)
        rightAnkle = p(.rightAnkle)
        nose = p(.nose)
        
        let confs = [
            c(.leftShoulder), c(.rightShoulder),
            c(.leftElbow), c(.rightElbow),
            c(.leftWrist), c(.rightWrist),
            c(.leftHip), c(.rightHip),
            c(.nose)
        ]
        confidence = confs.reduce(0, +) / Double(confs.count)
    }
    
    var hasUpperBody: Bool {
        confidence > 0.15 && shoulderWidth > 0.01
    }
    
    var shoulderWidth: CGFloat {
        abs(leftShoulder.x - rightShoulder.x)
    }
    
    var estimatedHeightFraction: Double {
        let top = max(nose.y, leftShoulder.y, rightShoulder.y)
        let bottom = min(leftAnkle.y, rightAnkle.y, leftHip.y, rightHip.y)
        return min(1.0, max(0.0, Double(top - bottom)))
    }
    
    func armsAwayFromTorso(minOffset: CGFloat) -> Bool {
        let torsoCenterX = (leftHip.x + rightHip.x + leftShoulder.x + rightShoulder.x) / 4.0
        let leftAway = abs(leftWrist.x - torsoCenterX) > minOffset
        let rightAway = abs(rightWrist.x - torsoCenterX) > minOffset
        let wristsNotTooHigh = (leftWrist.y < max(leftShoulder.y, rightShoulder.y) + 0.08) &&
        (rightWrist.y < max(leftShoulder.y, rightShoulder.y) + 0.08)
        return leftAway && rightAway && wristsNotTooHigh
    }
    
    func handsBehindHead() -> Bool {
        let headY = nose.y
        let shoulderY = max(leftShoulder.y, rightShoulder.y)
        
        let wristsNearHead = (abs(leftWrist.y - headY) < 0.18 && abs(rightWrist.y - headY) < 0.18)
        let elbowsUp = (leftElbow.y > shoulderY + 0.03) && (rightElbow.y > shoulderY + 0.03)
        let elbowWidth = abs(leftElbow.x - rightElbow.x)
        let elbowsWideEnough = elbowWidth > (shoulderWidth * 0.70)
        
        return wristsNearHead && elbowsUp && elbowsWideEnough
    }
    
    var headIsHighInFrame: Bool {
        nose.y > 0.70 || max(leftShoulder.y, rightShoulder.y) > 0.62
    }
}
