import Foundation
import UIKit

struct BaselineSession: Codable {
    let id: UUID
    let date: Date
    let userHeight: Double
    
    let frontMetadata: PhotoMetadata
    let sideMetadata: PhotoMetadata
    let backMetadata: PhotoMetadata
    
    let frontImagePath: String
    let sideImagePath: String
    let backImagePath: String
    
    init(
        userHeight: Double,
        frontPhoto: CapturedPhoto,
        sidePhoto: CapturedPhoto,
        backPhoto: CapturedPhoto
    ) throws {
        self.id = UUID()
        self.date = Date()
        self.userHeight = userHeight
        
        self.frontMetadata = frontPhoto.metadata
        self.sideMetadata = sidePhoto.metadata
        self.backMetadata = backPhoto.metadata
        
        self.frontImagePath = try Self.saveImage(frontPhoto.image, name: "baseline_front.jpg")
        self.sideImagePath  = try Self.saveImage(sidePhoto.image,  name: "baseline_side.jpg")
        self.backImagePath  = try Self.saveImage(backPhoto.image,  name: "baseline_back.jpg")
    }
    
    func loadImage(for stage: CaptureStage) -> UIImage? {
        switch stage {
        case .bodyFrontAFrame:
            return UIImage(contentsOfFile: frontImagePath)
        case .bodySideHandsBehindHeadRight:
            return UIImage(contentsOfFile: sideImagePath)
        case .bodyBackAFrame:
            return UIImage(contentsOfFile: backImagePath)
        default:
            return nil
        }
    }
    
    func getMetadata(for stage: CaptureStage) -> PhotoMetadata? {
        switch stage {
        case .bodyFrontAFrame:
            return frontMetadata
        case .bodySideHandsBehindHeadRight:
            return sideMetadata
        case .bodyBackAFrame:
            return backMetadata
        default:
            return nil
        }
    }
    
    private static func saveImage(_ image: UIImage, name: String) throws -> String {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = dir.appendingPathComponent(name)
        
        guard let data = image.jpegData(compressionQuality: 0.92) else {
            throw NSError(domain: "BaselineSession", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode image"])
        }
        try data.write(to: url, options: .atomic)
        return url.path
    }
}
