import SwiftUI

struct PermissionsView: View {
    @EnvironmentObject var session: CaptureSession
    @StateObject private var permissionsManager = PermissionsManager()
    
    @State private var isRequesting = false
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            // Header
            VStack(spacing: 16) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.blue)
                
                Text("Permissions Required")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("AuraTrack needs access to your camera, motion sensors, and photo library to capture and analyze your body composition.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            Spacer()
            
            // Permission cards
            VStack(spacing: 16) {
                PermissionCard(
                    icon: "camera.fill",
                    title: "Camera",
                    description: "To capture body photos",
                    status: permissionsManager.cameraPermission
                )
                
                PermissionCard(
                    icon: "gyroscope",
                    title: "Motion Sensors",
                    description: "To ensure phone is level",
                    status: permissionsManager.motionPermission
                )
                
                PermissionCard(
                    icon: "photo.fill",
                    title: "Photo Library",
                    description: "To save your progress photos",
                    status: permissionsManager.photoLibraryPermission
                )
            }
            .padding(.horizontal)
            
            Spacer()
            
            // Action buttons
            VStack(spacing: 16) {
                if permissionsManager.allPermissionsGranted {
                    Button(action: {
                        session.nextStage()
                    }) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(12)
                    }
                } else {
                    Button(action: {
                        requestPermissions()
                    }) {
                        HStack {
                            if isRequesting {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else {
                                Text("Grant Permissions")
                                    .font(.headline)
                            }
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(12)
                    }
                    .disabled(isRequesting)
                    
                    // Show settings button if any permission is denied
                    if permissionsManager.cameraPermission == .denied ||
                        permissionsManager.photoLibraryPermission == .denied {
                        Button(action: {
                            permissionsManager.openSettings()
                        }) {
                            Text("Open Settings")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 40)
        }
        .onAppear {
            permissionsManager.checkAllPermissions()
        }
    }
    
    private func requestPermissions() {
        isRequesting = true
        
        Task {
            await permissionsManager.requestAllPermissions()
            
            await MainActor.run {
                isRequesting = false
                
                // Auto-continue if all granted
                if permissionsManager.allPermissionsGranted {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        session.nextStage()
                    }
                }
            }
        }
    }
}

// MARK: - Permission Card Component

struct PermissionCard: View {
    let icon: String
    let title: String
    let description: String
    let status: PermissionsManager.PermissionStatus
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon
            ZStack {
                Circle()
                    .fill(iconBackgroundColor)
                    .frame(width: 50, height: 50)
                
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundColor(.white)
            }
            
            // Text
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Status indicator
            Image(systemName: statusIcon)
                .font(.system(size: 24))
                .foregroundColor(statusColor)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private var iconBackgroundColor: Color {
        switch status {
        case .authorized:
            return .blue
        case .denied, .restricted:
            return .gray
        case .notDetermined:
            return .orange
        }
    }
    
    private var statusIcon: String {
        switch status {
        case .authorized:
            return "checkmark.circle.fill"
        case .denied, .restricted:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        }
    }
    
    private var statusColor: Color {
        switch status {
        case .authorized:
            return .green
        case .denied, .restricted:
            return .red
        case .notDetermined:
            return .orange
        }
    }
}

// MARK: - Preview

#Preview {
    PermissionsView()
        .environmentObject(CaptureSession())
}
