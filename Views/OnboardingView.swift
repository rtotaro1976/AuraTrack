import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var session: CaptureSession
    
    @State private var feet: Int = 5
    @State private var inches: Int = 10
    
    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 8) {
                Text("AuraTrack Setup")
                    .font(.largeTitle).bold()
                Text("Enter your height so we can calibrate your tripod.")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 40)
            
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Feet").font(.caption).foregroundColor(.secondary)
                    Picker("Feet", selection: $feet) {
                        ForEach(4...7, id: \.self) { Text("\($0)") }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 120, height: 120)
                    .clipped()
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Inches").font(.caption).foregroundColor(.secondary)
                    Picker("Inches", selection: $inches) {
                        ForEach(0...11, id: \.self) { Text("\($0)") }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 120, height: 120)
                    .clipped()
                }
            }
            
            Text("Target camera height will be centered at your navel for best body measurement consistency.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                session.userProfile = UserProfile(heightFeet: feet, heightInches: inches, navelHeightRatio: 0.53)
                session.nextStage()
            } label: {
                Text("Continue")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            
            Spacer()
        }
    }
}
