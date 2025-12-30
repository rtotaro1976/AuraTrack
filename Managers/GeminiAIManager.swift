import Foundation
import UIKit

class GeminiAIManager: ObservableObject {
    @Published var isAnalyzing = false
    @Published var analysisProgress: Double = 0.0
    
    private let apiKey: String
    private let baseURL = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-exp:generateContent"
    
    init(apiKey: String) {
        self.apiKey = apiKey
    }
    
    func analyzePhotos(
        photos: [CaptureStage: CapturedPhoto],
        userProfile: UserProfile
    ) async throws -> BodyAnalysisResult {
        
        await MainActor.run {
            self.isAnalyzing = true
            self.analysisProgress = 0.0
        }
        
        defer {
            Task { @MainActor in
                self.isAnalyzing = false
            }
        }
        
        let payload = try prepareAnalysisPayload(photos: photos, userProfile: userProfile)
        await MainActor.run { self.analysisProgress = 0.2 }
        
        let response = try await makeAPIRequest(payload: payload)
        await MainActor.run { self.analysisProgress = 0.8 }
        
        let result = try parseResponse(response)
        await MainActor.run { self.analysisProgress = 1.0 }
        
        return result
    }
    
    private func prepareAnalysisPayload(
        photos: [CaptureStage: CapturedPhoto],
        userProfile: UserProfile
    ) throws -> [String: Any] {
        
        var imageParts: [[String: Any]] = []
        var metadataParts: [[String: Any]] = []
        
        // ✅ Body photos only for BF/measurements
        let stages: [CaptureStage] = [.bodyFrontAFrame, .bodySideHandsBehindHeadRight, .bodyBackAFrame]
        
        for stage in stages {
            guard let photo = photos[stage] else { continue }
            
            let normalizedImage = normalizeImage(photo.image, maxEdge: 1500)
            
            guard let imageData = normalizedImage.jpegData(compressionQuality: 0.85) else { continue }
            let base64Image = imageData.base64EncodedString()
            
            imageParts.append([
                "inline_data": [
                    "mime_type": "image/jpeg",
                    "data": base64Image
                ]
            ])
            
            metadataParts.append(photo.metadata.toDictionary())
        }
        
        let heightCm = userProfile.heightCm
        
        let prompt = """
        You are a clinical body composition analyzer. Analyze these three photos (front, side, back) of a person.
        
        User Profile:
        - Height: \(String(format: "%.1f", heightCm)) cm
        
        Photo Metadata:
        \(metadataParts.map { "\($0)" }.joined(separator: "\n"))
        
        Provide a detailed analysis including:
        1. Estimated body fat percentage (±2% accuracy)
        2. Key body measurements (chest, waist, hips, thighs in cm)
        3. Muscle development assessment
        4. Posture analysis
        5. Progress recommendations
        
        CRITICAL: Return ONLY valid JSON. No markdown, no code blocks, no preamble.
        Use this exact format:
        {
          "bodyFatPercentage": 15.5,
          "measurements": {
            "chest": 95.0,
            "waist": 80.0,
            "hips": 95.0,
            "leftThigh": 55.0,
            "rightThigh": 55.0
          },
          "muscleAssessment": {
            "overall": "moderate",
            "upperBody": "developing",
            "core": "average",
            "lowerBody": "strong"
          },
          "postureNotes": "Slight forward shoulder lean, otherwise aligned",
          "recommendations": [
            "Focus on upper back exercises",
            "Maintain current lower body training"
          ],
          "confidenceScore": 0.85
        }
        """
        
        return [
            "contents": [
                [
                    "parts": [
                        ["text": prompt]
                    ] + imageParts
                ]
            ],
            "generationConfig": [
                "temperature": 0.2,
                "topK": 40,
                "topP": 0.95,
                "maxOutputTokens": 2048,
                "responseMimeType": "application/json"
            ]
        ]
    }
    
    private func normalizeImage(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let currentMax = max(image.size.width, image.size.height)
        if currentMax <= maxEdge { return image }
        
        let scale = maxEdge / currentMax
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let resized = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return resized ?? image
    }
    
    private func makeAPIRequest(payload: [String: Any]) async throws -> [String: Any] {
        guard let url = URL(string: "\(baseURL)?key=\(apiKey)") else {
            throw AIError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        request.timeoutInterval = 60.0
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            if httpResponse.statusCode == 429 {
                try await Task.sleep(nanoseconds: 2_000_000_000)
                return try await makeAPIRequest(payload: payload)
            }
            throw AIError.apiError(httpResponse.statusCode)
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AIError.invalidResponse
        }
        
        return json
    }
    
    private func parseResponse(_ json: [String: Any]) throws -> BodyAnalysisResult {
        guard let candidates = json["candidates"] as? [[String: Any]],
              let firstCandidate = candidates.first,
              let content = firstCandidate["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let firstPart = parts.first,
              var text = firstPart["text"] as? String else {
            throw AIError.parsingFailed
        }
        
        text = text.replacingOccurrences(of: "```json", with: "")
        text = text.replacingOccurrences(of: "```", with: "")
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if let startIndex = text.firstIndex(of: "{"),
           let endIndex = text.lastIndex(of: "}") {
            text = String(text[startIndex...endIndex])
        }
        
        guard let jsonData = text.data(using: .utf8) else {
            throw AIError.parsingFailed
        }
        
        do {
            return try JSONDecoder().decode(BodyAnalysisResult.self, from: jsonData)
        } catch {
            throw AIError.parsingFailed
        }
    }
}

enum AIError: Error {
    case invalidURL
    case invalidResponse
    case apiError(Int)
    case parsingFailed
    case noContent
    
    var localizedDescription: String {
        switch self {
        case .invalidURL: return "Invalid API URL"
        case .invalidResponse: return "Invalid response from AI"
        case .apiError(let code): return "API error (code \(code))"
        case .parsingFailed: return "Failed to parse AI response"
        case .noContent: return "No content in response"
        }
    }
}
