import SwiftUI

struct LevelIndicator: View {
    let pitch: Double
    let roll: Double
    let isLevel: Bool
    
    var body: some View {
        ZStack {
            // Outer circle (level bounds)
            Circle()
                .stroke(isLevel ? Color.green : Color.white.opacity(0.3), lineWidth: 4)
            
            // Inner target circle
            Circle()
                .stroke(Color.white.opacity(0.5), lineWidth: 2)
                .frame(width: 40, height: 40)
            
            // Bubble (moves based on tilt)
            Circle()
                .fill(isLevel ? Color.green : Color.yellow)
                .frame(width: 30, height: 30)
                .shadow(color: .black.opacity(0.3), radius: 5)
                .offset(
                    x: CGFloat(roll) * 15,  // Scale roll to pixels
                    y: CGFloat(-pitch) * 15  // Negative because pitch is inverted
                )
                .animation(.spring(response: 0.3), value: roll)
                .animation(.spring(response: 0.3), value: pitch)
            
            // Center dot
            Circle()
                .fill(Color.white)
                .frame(width: 8, height: 8)
            
            // Crosshairs
            Path { path in
                path.move(to: CGPoint(x: 0, y: -100))
                path.addLine(to: CGPoint(x: 0, y: 100))
                path.move(to: CGPoint(x: -100, y: 0))
                path.addLine(to: CGPoint(x: 100, y: 0))
            }
            .stroke(Color.white.opacity(0.3), lineWidth: 1)
        }
        .frame(width: 200, height: 200)
    }
}
