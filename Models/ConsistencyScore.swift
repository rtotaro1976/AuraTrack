import Foundation

struct ConsistencyScore {
    let distanceMatch: Double      // 0-1 (1 = perfect match)
    let angleMatch: Double          // 0-1
    let lightingMatch: Double       // 0-1
    let framingMatch: Double        // 0-1
    let overallScore: Double        // 0-1 (average)
    
    var isGoodEnough: Bool {
        return overallScore >= 0.75  // 75% threshold
    }
    
    var feedbackMessage: String {
        if overallScore >= 0.9 { return "Excellent match! ✅" }
        if overallScore >= 0.75 { return "Good match ✓" }
        
        // Specific feedback
        var issues: [String] = []
        if distanceMatch < 0.7 { issues.append("distance") }
        if angleMatch < 0.7 { issues.append("phone angle") }
        if lightingMatch < 0.7 { issues.append("lighting") }
        if framingMatch < 0.7 { issues.append("framing") }
        
        return "Adjust: \(issues.joined(separator: ", "))"
    }
    
    var detailedFeedback: [String] {
        var feedback: [String] = []
        
        if distanceMatch < 0.7 {
            feedback.append("📏 Move closer or farther to match previous distance")
        }
        if angleMatch < 0.7 {
            feedback.append("📐 Adjust phone angle to match baseline")
        }
        if lightingMatch < 0.7 {
            feedback.append("💡 Lighting differs from baseline - adjust room lights")
        }
        if framingMatch < 0.7 {
            feedback.append("🖼️ Adjust distance to match body framing")
        }
        
        return feedback
    }
    
    static func calculate(
        current: PhotoMetadata,
        baseline: PhotoMetadata
    ) -> ConsistencyScore {
        // Distance match (within 10%)
        let distanceDiff = abs(current.distanceToSubject - baseline.distanceToSubject) / baseline.distanceToSubject
        let distanceMatch = max(0, 1.0 - (distanceDiff / 0.1))
        
        // Angle match (within 5 degrees)
        let pitchDiff = abs(current.pitch - baseline.pitch)
        let rollDiff = abs(current.roll - baseline.roll)
        let angleDiff = sqrt(pitchDiff * pitchDiff + rollDiff * rollDiff)
        let angleMatch = max(0, 1.0 - (angleDiff / 5.0))
        
        // Lighting match (within 20%)
        let lightingDiff = abs(current.lightingValue - baseline.lightingValue) / baseline.lightingValue
        let lightingMatch = max(0, 1.0 - (lightingDiff / 0.2))
        
        // Framing match (frame occupancy within 5%)
        let framingDiff = abs(current.frameOccupancy - baseline.frameOccupancy)
        let framingMatch = max(0, 1.0 - (framingDiff / 0.05))
        
        let overall = (distanceMatch + angleMatch + lightingMatch + framingMatch) / 4.0
        
        return ConsistencyScore(
            distanceMatch: distanceMatch,
            angleMatch: angleMatch,
            lightingMatch: lightingMatch,
            framingMatch: framingMatch,
            overallScore: overall
        )
    }
}
