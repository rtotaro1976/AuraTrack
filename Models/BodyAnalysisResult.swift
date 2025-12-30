import Foundation

struct BodyAnalysisResult: Codable {
    let bodyFatPercentage: Double
    let measurements: BodyMeasurements
    let muscleAssessment: MuscleAssessment
    let postureNotes: String
    let recommendations: [String]
    let confidenceScore: Double
}

struct BodyMeasurements: Codable {
    let chest: Double // cm
    let waist: Double // cm
    let hips: Double // cm
    let leftThigh: Double // cm
    let rightThigh: Double // cm
}

struct MuscleAssessment: Codable {
    let overall: String
    let upperBody: String
    let core: String
    let lowerBody: String
}
