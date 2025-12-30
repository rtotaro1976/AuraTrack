import SwiftUI
import ARKit
import RealityKit

struct ARFloorViewRepresentable: UIViewRepresentable {
    let floorManager: FloorDetectionManager
    
    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        
        // Configure AR
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        
        // Enable LiDAR scene reconstruction on Pro models
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        
        // Set delegate BEFORE running session
        arView.session.delegate = floorManager
        
        // Run session
        arView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        
        // Add coaching overlay (MAJOR UX BOOST)
        let coaching = ARCoachingOverlayView()
        coaching.session = arView.session
        coaching.goal = .horizontalPlane
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        coaching.frame = arView.bounds
        coaching.activatesAutomatically = true
        arView.addSubview(coaching)
        
        // Give manager a handle to the view (for raycasting)
        floorManager.attach(arView: arView)
        
        print("✅ ARView configured and session started")
        
        return arView
    }
    
    func updateUIView(_ uiView: ARView, context: Context) {
        // Update coaching overlay frame if needed
        if let coaching = uiView.subviews.first(where: { $0 is ARCoachingOverlayView }) {
            coaching.frame = uiView.bounds
        }
    }
    
    static func dismantleUIView(_ uiView: ARView, coordinator: ()) {
        uiView.session.pause()
        print("⏸️ ARView session paused")
    }
}
