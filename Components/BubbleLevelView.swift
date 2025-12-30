import SwiftUI

struct BubbleLevelView: View {
    /// pitch and roll in degrees (from DeviceLevelingManager)
    let pitch: Double
    let roll: Double
    
    /// tuning
    var greenThreshold: Double = 3.0     // ✅ loosened default (was ~2.0)
    var yellowThreshold: Double = 6.0
    var maxDisplayed: Double = 10.0
    
    /// smoothing for dot movement (0..1), higher = smoother
    var smoothing: Double = 0.22
    
    @State private var smoothedPitch: Double = 0
    @State private var smoothedRoll: Double = 0
    
    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.35))
                    .overlay(
                        Circle().stroke(Color.white.opacity(0.25), lineWidth: 2)
                    )
                
                // Crosshair lines
                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(height: 1)
                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 1)
                
                // Rings
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 1).padding(18)
                Circle().stroke(Color.white.opacity(0.10), lineWidth: 1).padding(36)
                
                // Green zone
                Circle()
                    .stroke(Color.green.opacity(0.35), lineWidth: 6)
                    .padding(44)
                
                // Bubble
                bubbleDot
            }
            .frame(width: 180, height: 180)
            .onChange(of: pitch) { _, _ in smoothUpdate() }
            .onChange(of: roll) { _, _ in smoothUpdate() }
            .onAppear { smoothUpdate(initial: true) }
            
            statusText
        }
    }
    
    private var bubbleDot: some View {
        let (x, y) = bubbleOffset(smoothedPitch, smoothedRoll)
        
        return Circle()
            .fill(statusColor)
            .frame(width: 18, height: 18)
            .overlay(Circle().stroke(Color.white.opacity(0.65), lineWidth: 1))
            .shadow(radius: 6)
            .offset(x: x, y: y)
            .animation(.easeOut(duration: 0.08), value: x)
            .animation(.easeOut(duration: 0.08), value: y)
    }
    
    private var statusText: some View {
        VStack(spacing: 4) {
            Text(statusLabel)
                .font(.headline)
                .foregroundColor(statusColor)
            
            Text("Pitch \(String(format: "%.1f", smoothedPitch))°  •  Roll \(String(format: "%.1f", smoothedRoll))°")
                .font(.caption)
                .foregroundColor(.white.opacity(0.85))
        }
    }
    
    // MARK: - Status
    
    private var tiltMagnitude: Double {
        max(abs(smoothedPitch), abs(smoothedRoll))
    }
    
    private var statusLabel: String {
        if tiltMagnitude <= greenThreshold { return "Level" }
        if tiltMagnitude <= yellowThreshold { return "Almost" }
        return "Adjust"
    }
    
    private var statusColor: Color {
        if tiltMagnitude <= greenThreshold { return .green }
        if tiltMagnitude <= yellowThreshold { return .yellow }
        return .red
    }
    
    // MARK: - Math
    
    private func bubbleOffset(_ pitch: Double, _ roll: Double) -> (CGFloat, CGFloat) {
        // Map degrees to dot position inside circle
        let radius: CGFloat = 70 // effective radius inside the 180 circle
        let p = clamp(pitch, -maxDisplayed, maxDisplayed) / maxDisplayed
        let r = clamp(roll,  -maxDisplayed, maxDisplayed) / maxDisplayed
        
        // NOTE: invert y so “tilt phone up” moves bubble visually up (feels natural)
        let x = CGFloat(r) * radius
        let y = CGFloat(-p) * radius
        
        // Keep inside circle
        let dist = sqrt(x*x + y*y)
        if dist > radius {
            let scale = radius / dist
            return (x * scale, y * scale)
        }
        return (x, y)
    }
    
    private func clamp(_ v: Double, _ minV: Double, _ maxV: Double) -> Double {
        Swift.max(minV, Swift.min(maxV, v))
    }
    
    private func smoothUpdate(initial: Bool = false) {
        if initial {
            smoothedPitch = pitch
            smoothedRoll = roll
            return
        }
        smoothedPitch = smoothedPitch + (pitch - smoothedPitch) * smoothing
        smoothedRoll  = smoothedRoll  + (roll  - smoothedRoll)  * smoothing
    }
}
