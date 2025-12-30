import UIKit
import CoreImage

struct QualityResult {
    let isAcceptable: Bool
    let reasons: [String]
    let blurScore: Double
    let tiltDegrees: Double
}

enum QualityEvaluator {
    /// Simple, fast blur proxy using edge energy (CoreImage).
    /// Higher blurScore => sharper.
    static func evaluate(image: UIImage, tiltDegrees: Double, maxTilt: Double) -> QualityResult {
        var reasons: [String] = []
        
        let blurScore = edgeEnergyScore(image: image)
        
        // Blur gate — tweak as needed after sampling.
        if blurScore < 0.08 {
            reasons.append("Image looks slightly blurry.")
        }
        
        // Tilt gate — do not “fix” large tilt; request retake.
        if abs(tiltDegrees) > maxTilt {
            reasons.append("Phone is tilted. Please level the camera.")
        }
        
        return QualityResult(
            isAcceptable: reasons.isEmpty,
            reasons: reasons,
            blurScore: blurScore,
            tiltDegrees: tiltDegrees
        )
    }
    
    private static func edgeEnergyScore(image: UIImage) -> Double {
        guard let ci = CIImage(image: image) else { return 0 }
        let edges = ci.applyingFilter("CIEdges", parameters: ["inputIntensity": 1.0])
        let extent = edges.extent
        
        // Downsample for speed
        let scale = min(1.0, 256.0 / max(extent.width, extent.height))
        let resized = edges.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        
        let ctx = CIContext(options: [CIContextOption.useSoftwareRenderer: false])
        guard let cg = ctx.createCGImage(resized, from: resized.extent) else { return 0 }
        
        let ui = UIImage(cgImage: cg)
        guard let data = ui.jpegData(compressionQuality: 0.7) else { return 0 }
        
        // Very rough heuristic: more edges => less compressible => larger file
        // Normalize by a baseline typical size.
        return min(1.0, Double(data.count) / 140000.0)
    }
}
