import SwiftUI

@main
struct AuraTrackApp: App {
    @StateObject private var captureSession = CaptureSession()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(captureSession)
        }
    }
}
