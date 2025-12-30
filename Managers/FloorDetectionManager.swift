import ARKit
import RealityKit
import Combine
import simd

final class FloorDetectionManager: NSObject, ObservableObject, ARSessionDelegate {
    
    @Published var floorDetected = false
    @Published var deviceHeightFromFloor: Double = 0.0   // meters
    @Published var floorConfidence: Double = 0.0
    @Published var isFloorStable: Bool = false
    
    private weak var arView: ARView?
    private var heightSamples: [Double] = []
    private let sampleWindow = 2
    private var detectionStartTime: Date?
    
    // MARK: - Lifecycle
    
    func attach(arView: ARView) {
        self.arView = arView
        detectionStartTime = Date()
        arView.session.delegate = self
    }
    
    /// ✅ IMPORTANT: explicitly release AR camera before AVCapture starts
    func stop() {
        arView?.session.pause()
        arView?.session.delegate = nil
        arView = nil
        heightSamples.removeAll()
    }
    
    // MARK: - ARSessionDelegate
    
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let arView else { return }
        
        let screenPoint = CGPoint(
            x: arView.bounds.midX,
            y: arView.bounds.maxY * 0.75
        )
        
        guard
            let query = arView.makeRaycastQuery(
                from: screenPoint,
                allowing: .existingPlaneGeometry,
                alignment: .horizontal
            ),
            let result = arView.session.raycast(query).first
        else {
            floorDetected = false
            isFloorStable = false
            floorConfidence = 0
            return
        }
        
        // ✅ FIX: ARRaycastResult has NO `.distance`
        // Extract Y translation from world transform
        let position = result.worldTransform.columns.3
        let heightMeters = abs(Double(position.y))
        
        deviceHeightFromFloor = heightMeters
        floorDetected = true
        floorConfidence = 1.0
        
        heightSamples.append(heightMeters)
        if heightSamples.count > sampleWindow {
            heightSamples.removeFirst()
        }
        
        if heightSamples.count == sampleWindow {
            let delta = abs(heightSamples[0] - heightSamples[1])
            isFloorStable = delta < 0.01   // ~1 cm
        }
    }
    
    func session(_ session: ARSession, didFailWithError error: Error) {
        print("❌ AR session failed:", error.localizedDescription)
    }
    
    func sessionWasInterrupted(_ session: ARSession) {
        print("⚠️ AR session interrupted")
    }
    
    // MARK: - Helpers
    
    func shouldShowFallback() -> Bool {
        guard let start = detectionStartTime else { return false }
        return Date().timeIntervalSince(start) > 4.0
    }
}
