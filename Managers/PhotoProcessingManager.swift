import UIKit
import Vision
import CoreImage
import Metal

class PhotoProcessingManager: ObservableObject {
    @Published var currentStep: String = ""
    @Published var progress: Double = 0.0
    
    private let targetResolution: CGFloat = 1500.0
    private let compressionQuality: CGFloat = 0.85
    
    // Shared CI context for better performance (Metal-backed if available)
    private lazy var ciContext: CIContext = {
        if let device = MTLCreateSystemDefaultDevice() {
            print("✅ Using Metal-backed CIContext")
            return CIContext(mtlDevice: device)
        }
        print("⚠️ Metal not available, using CPU CIContext")
        return CIContext()
    }()
    
    enum ProcessingError: Error {
        case invalidImage
        case segmentationFailed
        case cropFailed
        case processingFailed
        case noPoseDetected
        
        var localizedDescription: String {
            switch self {
            case .invalidImage:
                return "Invalid image data"
            case .segmentationFailed:
                return "Failed to segment person from background"
            case .cropFailed:
                return "Failed to crop image"
            case .processingFailed:
                return "Image processing failed"
            case .noPoseDetected:
                return "No person detected in image"
            }
        }
    }
    
    // MARK: - Main Processing Pipeline
    
    func processPhotos(_ photos: [CapturedPhoto]) async throws -> [UIImage] {
        var processedImages: [UIImage] = []
        
        for (index, photo) in photos.enumerated() {
            updateProgress(step: "Processing photo \(index + 1) of \(photos.count)", progress: 0.0)
            
            do {
                // Step 1: Segmentation with feathering
                let mask = try await performSegmentation(for: photo.image)
                
                // Step 2: Calculate crop bounds from pose
                let cropBounds = try await calculateCropBounds(for: photo.image)
                
                // Step 3: Crop both images
                guard let croppedOriginal = cropImage(photo.image, to: cropBounds),
                      let croppedMask = cropImage(mask, to: cropBounds) else {
                    throw ProcessingError.cropFailed
                }
                
                // Step 4: Normalize resolution for consistency
                let normalizedOriginal = normalizeResolution(croppedOriginal)
                let normalizedMask = normalizeResolution(croppedMask)
                
                // Step 5: Apply background blur using mask
                let finalImage = applyBackgroundBlur(
                    original: normalizedOriginal,
                    segmentationMask: normalizedMask,
                    blurRadius: 25.0
                )
                
                processedImages.append(finalImage)
                updateProgress(step: "Photo \(index + 1) complete", progress: 1.0)
                
            } catch ProcessingError.segmentationFailed {
                // Fallback: use cropped + normalized image without blur
                print("⚠️ Segmentation failed for photo \(index + 1), using original without blur")
                
                do {
                    let cropBounds = try await calculateCropBounds(for: photo.image)
                    guard let cropped = cropImage(photo.image, to: cropBounds) else {
                        throw ProcessingError.cropFailed
                    }
                    let normalized = normalizeResolution(cropped)
                    processedImages.append(normalized)
                    updateProgress(step: "Photo \(index + 1) complete (fallback)", progress: 1.0)
                } catch {
                    // Last resort: just normalize the original
                    let normalized = normalizeResolution(photo.image)
                    processedImages.append(normalized)
                    updateProgress(step: "Photo \(index + 1) complete (minimal processing)", progress: 1.0)
                }
            }
        }
        
        return processedImages
    }
    
    // MARK: - Segmentation with Feathering
    
    private func performSegmentation(for image: UIImage) async throws -> UIImage {
        guard let ciImage = CIImage(image: image) else {
            throw ProcessingError.invalidImage
        }
        
        updateProgress(step: "Segmenting person from background...", progress: 0.2)
        
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        
        let handler = VNImageRequestHandler(ciImage: ciImage, options: [:])
        try handler.perform([request])
        
        guard let result = request.results?.first else {
            throw ProcessingError.segmentationFailed
        }
        
        let maskBuffer = result.pixelBuffer
        
        // Convert to CIImage for processing
        let maskCIImage = CIImage(cvPixelBuffer: maskBuffer)
        
        // Apply morphological close to reduce halos
        // Dilate first (expand white areas)
        let dilateFilter = CIFilter(name: "CIMorphologyMaximum")
        dilateFilter?.setValue(maskCIImage, forKey: kCIInputImageKey)
        dilateFilter?.setValue(2, forKey: kCIInputRadiusKey)
        
        // Then erode (shrink white areas back)
        let erodeFilter = CIFilter(name: "CIMorphologyMinimum")
        erodeFilter?.setValue(dilateFilter?.outputImage, forKey: kCIInputImageKey)
        erodeFilter?.setValue(2, forKey: kCIInputRadiusKey)
        
        // Apply slight blur for feathering edges
        let blurFilter = CIFilter(name: "CIGaussianBlur")
        blurFilter?.setValue(erodeFilter?.outputImage ?? maskCIImage, forKey: kCIInputImageKey)
        blurFilter?.setValue(1.5, forKey: kCIInputRadiusKey)
        
        guard let processedMask = blurFilter?.outputImage,
              let cgMask = ciContext.createCGImage(processedMask, from: maskCIImage.extent) else {
            throw ProcessingError.segmentationFailed
        }
        
        let maskImage = UIImage(cgImage: cgMask)
        
        updateProgress(step: "Segmentation complete", progress: 0.4)
        
        return maskImage
    }
    
    // MARK: - Crop Bounds Calculation
    
    private func calculateCropBounds(for image: UIImage) async throws -> CGRect {
        guard let ciImage = CIImage(image: image) else {
            throw ProcessingError.invalidImage
        }
        
        updateProgress(step: "Detecting pose for crop...", progress: 0.5)
        
        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(ciImage: ciImage, options: [:])
        
        try handler.perform([request])
        
        guard let observation = request.results?.first else {
            throw ProcessingError.noPoseDetected
        }
        
        // Get all recognized points
        var points: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint] = [:]
        
        let joints: [VNHumanBodyPoseObservation.JointName] = [
            .nose, .neck,
            .leftShoulder, .rightShoulder,
            .leftElbow, .rightElbow,
            .leftWrist, .rightWrist,
            .leftHip, .rightHip,
            .leftKnee, .rightKnee,
            .leftAnkle, .rightAnkle
        ]
        
        for joint in joints {
            if let point = try? observation.recognizedPoint(joint) {
                points[joint] = point
            }
        }
        
        guard !points.isEmpty else {
            throw ProcessingError.noPoseDetected
        }
        
        // Calculate bounding box with padding
        var minX: CGFloat = 1.0
        var maxX: CGFloat = 0.0
        var minY: CGFloat = 1.0
        var maxY: CGFloat = 0.0
        
        for (_, point) in points where point.confidence > 0.3 {
            minX = min(minX, point.location.x)
            maxX = max(maxX, point.location.x)
            minY = min(minY, point.location.y)
            maxY = max(maxY, point.location.y)
        }
        
        // Add padding (10% on each side)
        let width = maxX - minX
        let height = maxY - minY
        let padding: CGFloat = 0.1
        
        minX = max(0, minX - width * padding)
        maxX = min(1, maxX + width * padding)
        minY = max(0, minY - height * padding)
        maxY = min(1, maxY + height * padding)
        
        // Convert from Vision coordinates (bottom-left origin) to image coordinates (top-left origin)
        let imageHeight = image.size.height
        let imageWidth = image.size.width
        
        let cropRect = CGRect(
            x: minX * imageWidth,
            y: (1 - maxY) * imageHeight,  // Flip Y
            width: (maxX - minX) * imageWidth,
            height: (maxY - minY) * imageHeight
        )
        
        updateProgress(step: "Crop bounds calculated", progress: 0.6)
        
        return cropRect
    }
    
    // MARK: - Image Cropping
    
    private func cropImage(_ image: UIImage, to rect: CGRect) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        
        // Scale rect to match CGImage coordinate space
        let scale = image.scale
        let scaledRect = CGRect(
            x: rect.origin.x * scale,
            y: rect.origin.y * scale,
            width: rect.size.width * scale,
            height: rect.size.height * scale
        )
        
        guard let croppedCGImage = cgImage.cropping(to: scaledRect) else {
            return nil
        }
        
        return UIImage(cgImage: croppedCGImage, scale: image.scale, orientation: image.imageOrientation)
    }
    
    // MARK: - Resolution Normalization
    
    private func normalizeResolution(_ image: UIImage) -> UIImage {
        let currentMaxEdge = max(image.size.width, image.size.height)
        
        // Already at or below target
        if currentMaxEdge <= targetResolution {
            return image
        }
        
        updateProgress(step: "Normalizing resolution...", progress: 0.7)
        
        let scale = targetResolution / currentMaxEdge
        let newSize = CGSize(
            width: image.size.width * scale,
            height: image.size.height * scale
        )
        
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return resizedImage ?? image
    }
    
    // MARK: - Background Blur
    
    private func applyBackgroundBlur(
        original: UIImage,
        segmentationMask: UIImage,
        blurRadius: CGFloat
    ) -> UIImage {
        guard let originalCI = CIImage(image: original),
              let maskCI = CIImage(image: segmentationMask) else {
            return original
        }
        
        updateProgress(step: "Applying background blur...", progress: 0.8)
        
        // Scale mask to match original if needed
        let scaledMask: CIImage
        if maskCI.extent != originalCI.extent {
            let scaleX = originalCI.extent.width / maskCI.extent.width
            let scaleY = originalCI.extent.height / maskCI.extent.height
            scaledMask = maskCI.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        } else {
            scaledMask = maskCI
        }
        
        // Create blurred version of original
        guard let blurFilter = CIFilter(name: "CIGaussianBlur") else {
            return original
        }
        
        blurFilter.setValue(originalCI, forKey: kCIInputImageKey)
        blurFilter.setValue(blurRadius, forKey: kCIInputRadiusKey)
        
        guard let blurred = blurFilter.outputImage else {
            return original
        }
        
        // Crop blurred image to original extent (blur expands the image)
        let croppedBlurred = blurred.cropped(to: originalCI.extent)
        
        // Blend using mask
        // White in mask = original (person), Black in mask = blurred (background)
        guard let blendFilter = CIFilter(name: "CIBlendWithMask") else {
            return original
        }
        
        blendFilter.setValue(originalCI, forKey: kCIInputImageKey)
        blendFilter.setValue(croppedBlurred, forKey: kCIInputBackgroundImageKey)
        blendFilter.setValue(scaledMask, forKey: kCIInputMaskImageKey)
        
        guard let outputImage = blendFilter.outputImage else {
            return original
        }
        
        // Render final image
        guard let cgImage = ciContext.createCGImage(outputImage, from: originalCI.extent) else {
            return original
        }
        
        updateProgress(step: "Blur complete", progress: 0.9)
        
        return UIImage(cgImage: cgImage)
    }
    
    // MARK: - Progress Updates
    
    private func updateProgress(step: String, progress: Double) {
        DispatchQueue.main.async {
            self.currentStep = step
            self.progress = progress
            print("📊 Processing: \(step) (\(Int(progress * 100))%)")
        }
    }
    
    // MARK: - Export with Consistent Compression
    
    func exportImage(_ image: UIImage) -> Data? {
        return image.jpegData(compressionQuality: compressionQuality)
    }
}
