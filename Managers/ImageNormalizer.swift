import UIKit
import CoreImage
import Vision

enum ImageNormalizer {
    struct NormalizedOutput {
        let image: UIImage
        let appliedRotationDegrees: Double
        let appliedCropRect: CGRect
        let didBlurBackground: Bool
    }
    
    static func normalize(
        image: UIImage,
        profile: CaptureProfile,
        rollDegrees: Double
    ) async -> NormalizedOutput {
        
        var working = image
        if working.imageOrientation != .up {
            working = working.fixedOrientation()
        }
        
        let appliedRotation = clamp(rollDegrees, min: -profile.maxTiltDegrees, max: profile.maxTiltDegrees)
        if abs(appliedRotation) > 0.1 {
            working = rotate(image: working, degrees: -appliedRotation) ?? working
        }
        
        let (cropped, cropRect) = centerCrop(image: working, aspect: profile.outputAspect)
        let resized = resizeLongestEdge(image: cropped, longestEdge: profile.outputLongEdgePx)
        
        if profile.allowBackgroundBlur {
            if let blurred = await blurBackgroundBestEffort(image: resized) {
                return NormalizedOutput(
                    image: blurred,
                    appliedRotationDegrees: appliedRotation,
                    appliedCropRect: cropRect,
                    didBlurBackground: true
                )
            }
        }
        
        return NormalizedOutput(
            image: resized,
            appliedRotationDegrees: appliedRotation,
            appliedCropRect: cropRect,
            didBlurBackground: false
        )
    }
    
    // MARK: - Helpers
    
    private static func clamp(_ v: Double, min: Double, max: Double) -> Double {
        Swift.max(min, Swift.min(max, v))
    }
    
    private static func rotate(image: UIImage, degrees: Double) -> UIImage? {
        let radians = CGFloat(degrees * .pi / 180.0)
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: image.size.width / 2, y: image.size.height / 2)
            cg.rotate(by: radians)
            cg.translateBy(x: -image.size.width / 2, y: -image.size.height / 2)
            image.draw(at: .zero)
        }
    }
    
    private static func centerCrop(image: UIImage, aspect: CGFloat) -> (UIImage, CGRect) {
        let w = image.size.width
        let h = image.size.height
        let currentAspect = w / h
        
        let cropRect: CGRect
        if currentAspect > aspect {
            let newW = h * aspect
            let x = (w - newW) / 2
            cropRect = CGRect(x: x, y: 0, width: newW, height: h)
        } else {
            let newH = w / aspect
            let y = (h - newH) / 2
            cropRect = CGRect(x: 0, y: y, width: w, height: newH)
        }
        
        guard let cg = image.cgImage,
              let croppedCG = cg.cropping(to: cropRect) else {
            return (image, CGRect(origin: .zero, size: image.size))
        }
        return (UIImage(cgImage: croppedCG), cropRect)
    }
    
    private static func resizeLongestEdge(image: UIImage, longestEdge: CGFloat) -> UIImage {
        let w = image.size.width
        let h = image.size.height
        let maxEdge = max(w, h)
        if maxEdge <= longestEdge { return image }
        
        let scale = longestEdge / maxEdge
        let newSize = CGSize(width: w * scale, height: h * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
    
    private static func blurBackgroundBestEffort(image: UIImage) async -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .balanced
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        // ✅ iOS 17: do not set usesCPUOnly (deprecated)
        
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        do { try handler.perform([request]) } catch { return nil }
        
        guard let result = request.results?.first as? VNPixelBufferObservation else { return nil }
        let maskBuffer = result.pixelBuffer
        
        let ciInput = CIImage(cgImage: cg)
        
        // ✅ Fix: create mask CIImage first, then scale it using its own extent
        let rawMask = CIImage(cvPixelBuffer: maskBuffer)
        let scaleX = ciInput.extent.width / rawMask.extent.width
        let scaleY = ciInput.extent.height / rawMask.extent.height
        let ciMask = rawMask.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        
        let blurred = ciInput.applyingFilter("CIGaussianBlur", parameters: ["inputRadius": 10.0])
        let invertedMask = ciMask.applyingFilter("CIColorInvert")
        
        let blend = blurred.applyingFilter("CIBlendWithMask", parameters: [
            "inputBackgroundImage": ciInput,
            "inputMaskImage": invertedMask
        ])
        
        let ctx = CIContext()
        guard let outCG = ctx.createCGImage(blend, from: ciInput.extent) else { return nil }
        return UIImage(cgImage: outCG)
    }
}
