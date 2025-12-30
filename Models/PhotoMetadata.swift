import CoreLocation
import CoreMotion
import AVFoundation

struct PhotoMetadata: Codable {
    // Device orientation
    let pitch: Double
    let roll: Double
    let yaw: Double
    
    // Camera settings
    let focalLength: Double
    let iso: Double  // CHANGED: Float -> Double
    let exposureTime: Double
    let aperture: Double  // CHANGED: Float -> Double
    
    // Geometric data (stored in inches)
    let userHeight: Double // inches
    let deviceHeight: Double // inches from floor
    let distanceToSubject: Double // meters
    
    // Environmental
    let lightingValue: Double
    let timestamp: Date
    
    // AI processing hints
    let captureStage: String // "front", "side", "back"
    let frameOccupancy: Double // 0.0-1.0
    
    func toDictionary() -> [String: Any] {
        return [
            "pitch": pitch,
            "roll": roll,
            "yaw": yaw,
            "focalLength": focalLength,
            "iso": iso,
            "exposureTime": exposureTime,
            "aperture": aperture,
            "userHeight": userHeight * 2.54, // Convert to cm for AI
            "deviceHeight": deviceHeight * 2.54, // Convert to cm for AI
            "distanceToSubject": distanceToSubject,
            "lightingValue": lightingValue,
            "timestamp": ISO8601DateFormatter().string(from: timestamp),
            "captureStage": captureStage,
            "frameOccupancy": frameOccupancy
        ]
    }
    
    // Calculate EV (Exposure Value)
    var exposureValue: Double {
        guard iso > 0, exposureTime > 0, aperture > 0 else { return 0 }
        
        let ev = log2((aperture * aperture) / exposureTime) - log2(iso / 100.0)
        return ev
    }
    
    // Check if lighting is consistent with another photo (within 20%)
    func hasConsistentLighting(with other: PhotoMetadata) -> Bool {
        let diff = abs(lightingValue - other.lightingValue) / other.lightingValue
        return diff < 0.2
    }
    
    // Check if distance is consistent with another photo (within 10%)
    func hasConsistentDistance(with other: PhotoMetadata) -> Bool {
        let diff = abs(distanceToSubject - other.distanceToSubject) / other.distanceToSubject
        return diff < 0.1
    }
    
    // Check if angles are consistent with another photo (within 5 degrees)
    func hasConsistentAngles(with other: PhotoMetadata) -> Bool {
        let pitchDiff = abs(pitch - other.pitch)
        let rollDiff = abs(roll - other.roll)
        return pitchDiff < 5.0 && rollDiff < 5.0
    }
}
