import AVFoundation
import CoreMotion
import UIKit

class CameraManager: NSObject, ObservableObject {
    @Published var isSessionRunning = false
    @Published var isExposureLocked = false
    @Published var isWhiteBalanceLocked = false
    
    private let captureSession = AVCaptureSession()
    private var photoOutput = AVCapturePhotoOutput()
    private var videoDataOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "camera.session.queue")
    private let videoQueue = DispatchQueue(label: "camera.video.queue")
    
    private var currentDevice: AVCaptureDevice?
    
    weak var sampleBufferDelegate: AVCaptureVideoDataOutputSampleBufferDelegate?
    
    var previewLayer: AVCaptureVideoPreviewLayer {
        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill
        return layer
    }
    
    override init() {
        super.init()
        setupCaptureSession()
    }
    
    private func setupCaptureSession() {
        captureSession.sessionPreset = .photo
        
        // Force wide-angle camera at 1x (no lens switching)
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            print("❌ No rear wide-angle camera available")
            return
        }
        
        currentDevice = camera
        
        do {
            let input = try AVCaptureDeviceInput(device: camera)
            
            if captureSession.canAddInput(input) {
                captureSession.addInput(input)
            }
            
            // Configure camera device
            try camera.lockForConfiguration()
            
            // Lock to 1x zoom (wide angle) - no need to check if supported
            camera.videoZoomFactor = 1.0
            
            // Set focus mode for consistency
            if camera.isFocusModeSupported(.continuousAutoFocus) {
                camera.focusMode = .continuousAutoFocus
            }
            
            camera.unlockForConfiguration()
            
            // Photo output - FIXED: Use maxPhotoDimensions instead of deprecated properties
            if #available(iOS 16.0, *) {
                photoOutput.maxPhotoDimensions = camera.activeFormat.supportedMaxPhotoDimensions.first ?? CMVideoDimensions(width: 4032, height: 3024)
            } else {
                photoOutput.isHighResolutionCaptureEnabled = true
            }
            
            photoOutput.maxPhotoQualityPrioritization = .quality
            
            if captureSession.canAddOutput(photoOutput) {
                captureSession.addOutput(photoOutput)
            }
            
            // Video output for pose detection
            videoDataOutput = AVCaptureVideoDataOutput()
            videoDataOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            videoDataOutput.alwaysDiscardsLateVideoFrames = true
            
            if captureSession.canAddOutput(videoDataOutput) {
                captureSession.addOutput(videoDataOutput)
            }
            
            print("✅ Camera capture session configured with consistency settings")
            
        } catch {
            print("❌ Error setting up camera: \(error)")
        }
    }
    
    // MARK: - Camera Locking for Consistency
    
    func lockExposureAndWhiteBalance() {
        guard let device = currentDevice else { return }
        
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                
                // Lock exposure
                if device.isExposureModeSupported(.locked) {
                    device.exposureMode = .locked
                    DispatchQueue.main.async {
                        self.isExposureLocked = true
                    }
                    print("🔒 Exposure locked")
                }
                
                // Lock white balance
                if device.isWhiteBalanceModeSupported(.locked) {
                    device.whiteBalanceMode = .locked
                    DispatchQueue.main.async {
                        self.isWhiteBalanceLocked = true
                    }
                    print("🔒 White balance locked")
                }
                
                device.unlockForConfiguration()
                
            } catch {
                print("❌ Failed to lock camera settings: \(error)")
            }
        }
    }
    
    func unlockExposureAndWhiteBalance() {
        guard let device = currentDevice else { return }
        
        sessionQueue.async {
            do {
                try device.lockForConfiguration()
                
                // Unlock exposure
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                    DispatchQueue.main.async {
                        self.isExposureLocked = false
                    }
                    print("🔓 Exposure unlocked")
                }
                
                // Unlock white balance
                if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                    DispatchQueue.main.async {
                        self.isWhiteBalanceLocked = false
                    }
                    print("🔓 White balance unlocked")
                }
                
                device.unlockForConfiguration()
                
            } catch {
                print("❌ Failed to unlock camera settings: \(error)")
            }
        }
    }
    
    // CRITICAL FIX: Method to set video delegate after initialization
    func setVideoDelegate(_ delegate: AVCaptureVideoDataOutputSampleBufferDelegate) {
        sampleBufferDelegate = delegate
        videoDataOutput.setSampleBufferDelegate(delegate, queue: videoQueue)
        print("✅ Video delegate set for pose detection")
    }
    
    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
                DispatchQueue.main.async {
                    self.isSessionRunning = true
                    print("✅ Camera session started")
                }
            }
        }
    }
    
    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
                DispatchQueue.main.async {
                    self.isSessionRunning = false
                    print("⏸️ Camera session stopped")
                }
            }
        }
    }
    
    func capturePhoto(completion: @escaping (Result<(UIImage, CameraMetadata), CameraError>) -> Void) {
        let settings = AVCapturePhotoSettings()
        settings.photoQualityPrioritization = .quality
        
        // Disable HDR for consistency (if available)
        if #available(iOS 16.0, *) {
            // Modern iOS - use maxPhotoDimensions set during init
        } else {
            settings.isHighResolutionPhotoEnabled = true
        }
        
        // FIXED: Use videoRotationAngle instead of deprecated videoOrientation
        if let connection = photoOutput.connection(with: .video) {
            if #available(iOS 17.0, *) {
                connection.videoRotationAngle = 0 // Portrait
            } else {
                connection.videoOrientation = .portrait
            }
        }
        
        let processor = PhotoCaptureProcessor(completion: completion)
        photoOutput.capturePhoto(with: settings, delegate: processor)
    }
}

// MARK: - Photo Capture Processor
class PhotoCaptureProcessor: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (Result<(UIImage, CameraMetadata), CameraError>) -> Void
    
    init(completion: @escaping (Result<(UIImage, CameraMetadata), CameraError>) -> Void) {
        self.completion = completion
    }
    
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil else {
            completion(.failure(.captureFailed))
            return
        }
        
        guard let imageData = photo.fileDataRepresentation(),
              var image = UIImage(data: imageData) else {
            completion(.failure(.invalidImage))
            return
        }
        
        // CRITICAL: Ensure consistent orientation (always portrait, never mirrored)
        if image.imageOrientation != .up {
            image = image.fixedOrientation()
        }
        
        // Extract metadata from EXIF
        var focalLength: Double = 26.0
        var iso: Double = 0
        var exposureTime: Double = 0
        var aperture: Double = 1.8
        
        if let exif = photo.metadata[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            if let focalLengthValue = exif[kCGImagePropertyExifFocalLength as String] as? Double {
                focalLength = focalLengthValue
            }
            
            if let isoArray = exif[kCGImagePropertyExifISOSpeedRatings as String] as? [Int],
               let isoValue = isoArray.first {
                iso = Double(isoValue)
            }
            
            if let expTime = exif[kCGImagePropertyExifExposureTime as String] as? Double {
                exposureTime = expTime
            }
            
            if let fNumber = exif[kCGImagePropertyExifFNumber as String] as? Double {
                aperture = fNumber
            } else if let fNumberFloat = exif[kCGImagePropertyExifFNumber as String] as? Float {
                aperture = Double(fNumberFloat)
            }
        }
        
        let metadata = CameraMetadata(
            focalLength: focalLength,
            iso: iso,
            exposureTime: exposureTime,
            aperture: aperture,
            lightingValue: calculateLightingValue(iso: iso, exposureTime: exposureTime)
        )
        
        completion(.success((image, metadata)))
    }
    
    private func calculateLightingValue(iso: Double, exposureTime: Double) -> Double {
        guard iso > 0, exposureTime > 0 else { return 0 }
        let ev = log2(100.0 / (iso * exposureTime))
        return ev
    }
}

// MARK: - UIImage Extension for Orientation Fix
extension UIImage {
    func fixedOrientation() -> UIImage {
        guard imageOrientation != .up else { return self }
        
        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        draw(in: CGRect(origin: .zero, size: size))
        let normalizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return normalizedImage ?? self
    }
}

// MARK: - Supporting Types
struct CameraMetadata {
    let focalLength: Double
    let iso: Double
    let exposureTime: Double
    let aperture: Double
    let lightingValue: Double
}

enum CameraError: Error {
    case captureFailed
    case invalidImage
    case notAuthorized
    
    var localizedDescription: String {
        switch self {
        case .captureFailed:
            return "Photo capture failed"
        case .invalidImage:
            return "Invalid image data"
        case .notAuthorized:
            return "Camera access not authorized"
        }
    }
}
