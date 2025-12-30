import SwiftUI

struct GhostOverlay: View {
    let referenceImage: UIImage?
    let opacity: Double
    let showEdges: Bool
    
    init(referenceImage: UIImage?, opacity: Double = 0.3, showEdges: Bool = false) {
        self.referenceImage = referenceImage
        self.opacity = opacity
        self.showEdges = showEdges
    }
    
    var body: some View {
        if let image = referenceImage {
            if showEdges {
                // Edge detection overlay
                Image(uiImage: detectEdges(image))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .opacity(opacity)
                    .allowsHitTesting(false)
            } else {
                // Regular ghost overlay
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .opacity(opacity)
                    .allowsHitTesting(false)
            }
        }
    }
    
    private func detectEdges(_ image: UIImage) -> UIImage {
        guard let ciImage = CIImage(image: image) else { return image }
        
        let filter = CIFilter(name: "CIEdges")
        filter?.setValue(ciImage, forKey: kCIInputImageKey)
        filter?.setValue(1.0, forKey: kCIInputIntensityKey)
        
        guard let output = filter?.outputImage else { return image }
        
        let context = CIContext()
        guard let cgImage = context.createCGImage(output, from: output.extent) else {
            return image
        }
        
        return UIImage(cgImage: cgImage)
    }
}
