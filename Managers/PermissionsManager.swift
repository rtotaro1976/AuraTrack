import AVFoundation
import CoreMotion
import Photos
import UIKit

class PermissionsManager: ObservableObject {
    @Published var cameraPermission: PermissionStatus = .notDetermined
    @Published var motionPermission: PermissionStatus = .notDetermined
    @Published var photoLibraryPermission: PermissionStatus = .notDetermined
    
    @Published var allPermissionsGranted = false
    
    enum PermissionStatus {
        case notDetermined
        case authorized
        case denied
        case restricted
    }
    
    private let motionManager = CMMotionManager()
    
    init() {
        checkAllPermissions()
    }
    
    // MARK: - Check All Permissions
    
    func checkAllPermissions() {
        checkCameraPermission()
        checkMotionPermission()
        checkPhotoLibraryPermission()
        updateAllPermissionsStatus()
    }
    
    private func updateAllPermissionsStatus() {
        allPermissionsGranted = cameraPermission == .authorized &&
        motionPermission == .authorized &&
        photoLibraryPermission == .authorized
    }
    
    // MARK: - Camera Permission
    
    func checkCameraPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraPermission = .authorized
        case .notDetermined:
            cameraPermission = .notDetermined
        case .denied:
            cameraPermission = .denied
        case .restricted:
            cameraPermission = .restricted
        @unknown default:
            cameraPermission = .notDetermined
        }
    }
    
    func requestCameraPermission() async -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            await MainActor.run {
                cameraPermission = granted ? .authorized : .denied
                updateAllPermissionsStatus()
            }
            return granted
        } else {
            await MainActor.run {
                checkCameraPermission()
                updateAllPermissionsStatus()
            }
            return status == .authorized
        }
    }
    
    // MARK: - Motion Permission (Gyroscope/Accelerometer)
    
    func checkMotionPermission() {
        // Motion data doesn't require explicit permission in iOS
        // But we check if the hardware is available
        if motionManager.isGyroAvailable && motionManager.isAccelerometerAvailable {
            motionPermission = .authorized
        } else {
            motionPermission = .restricted
        }
    }
    
    func requestMotionPermission() async -> Bool {
        // Motion data is always available if hardware exists
        // No explicit permission request needed
        await MainActor.run {
            checkMotionPermission()
            updateAllPermissionsStatus()
        }
        return motionPermission == .authorized
    }
    
    // MARK: - Photo Library Permission
    
    func checkPhotoLibraryPermission() {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        
        switch status {
        case .authorized, .limited:
            photoLibraryPermission = .authorized
        case .notDetermined:
            photoLibraryPermission = .notDetermined
        case .denied:
            photoLibraryPermission = .denied
        case .restricted:
            photoLibraryPermission = .restricted
        @unknown default:
            photoLibraryPermission = .notDetermined
        }
    }
    
    func requestPhotoLibraryPermission() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        
        if status == .notDetermined {
            let newStatus = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            await MainActor.run {
                photoLibraryPermission = (newStatus == .authorized || newStatus == .limited) ? .authorized : .denied
                updateAllPermissionsStatus()
            }
            return newStatus == .authorized || newStatus == .limited
        } else {
            await MainActor.run {
                checkPhotoLibraryPermission()
                updateAllPermissionsStatus()
            }
            return status == .authorized || status == .limited
        }
    }
    
    // MARK: - Request All Permissions
    
    func requestAllPermissions() async {
        print("📋 Requesting all permissions...")
        
        // Request camera
        let cameraGranted = await requestCameraPermission()
        print("📷 Camera: \(cameraGranted ? "✅" : "❌")")
        
        // Check motion (always available if hardware exists)
        let motionGranted = await requestMotionPermission()
        print("📱 Motion: \(motionGranted ? "✅" : "❌")")
        
        // Request photo library
        let photoGranted = await requestPhotoLibraryPermission()
        print("🖼️ Photo Library: \(photoGranted ? "✅" : "❌")")
        
        await MainActor.run {
            updateAllPermissionsStatus()
            
            if allPermissionsGranted {
                print("✅ All permissions granted")
            } else {
                print("⚠️ Some permissions denied")
            }
        }
    }
    
    // MARK: - Open Settings
    
    func openSettings() {
        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
            if UIApplication.shared.canOpenURL(settingsURL) {
                UIApplication.shared.open(settingsURL)
            }
        }
    }
    
    // MARK: - Permission Status Helpers
    
    func getPermissionIcon(_ status: PermissionStatus) -> String {
        switch status {
        case .authorized:
            return "checkmark.circle.fill"
        case .denied, .restricted:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        }
    }
    
    func getPermissionColor(_ status: PermissionStatus) -> UIColor {
        switch status {
        case .authorized:
            return .systemGreen
        case .denied, .restricted:
            return .systemRed
        case .notDetermined:
            return .systemOrange
        }
    }
    
    func getPermissionStatusText(_ status: PermissionStatus) -> String {
        switch status {
        case .authorized:
            return "Granted"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .notDetermined:
            return "Not Requested"
        }
    }
}
