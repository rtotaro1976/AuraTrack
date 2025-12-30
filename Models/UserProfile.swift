import Foundation

/// User profile stored in inches for US UX, with metric helpers for AI.
/// Height input should be in ft/in.
struct UserProfile: Codable {
    let id: UUID
    let heightInches: Double
    let createdAt: Date
    
    /// Navel height ratio. Empirically good for body comp / measurements.
    /// You can allow tweaking later (0.52–0.54).
    let navelHeightRatio: Double
    
    init(heightFeet: Int, heightInches: Int, navelHeightRatio: Double = 0.53) {
        self.id = UUID()
        self.heightInches = Double(heightFeet * 12 + heightInches)
        self.createdAt = Date()
        self.navelHeightRatio = navelHeightRatio
    }
    
    // MARK: - AI helpers
    
    var heightCm: Double { heightInches * 2.54 }
    
    /// Target camera lens height from floor (inches) for body photos.
    /// This is the "navel-centered lens" spec.
    var targetLensHeightInches: Double { heightInches * navelHeightRatio }
    
    var targetLensHeightCm: Double { targetLensHeightInches * 2.54 }
}
