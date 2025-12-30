import SwiftUI

struct StabilityTimer: View {
    let progress: Double
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.3), lineWidth: 10)
            
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    Color.green,
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.1), value: progress)
            
            Text(String(format: "%.1f", (1 - progress) * 2))
                .font(.title)
                .fontWeight(.bold)
                .foregroundColor(.white)
        }
    }
}
