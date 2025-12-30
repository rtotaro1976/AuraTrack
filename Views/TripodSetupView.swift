import SwiftUI

struct TripodSetupView: View {
    @EnvironmentObject var session: CaptureSession
    @StateObject private var floorManager = FloorDetectionManager()
    @StateObject private var levelingManager = DeviceLevelingManager()
    
    @State private var mode: Mode = .height
    @State private var currentLensHeightInches: Double = 0.0
    
    @State private var precisionMode: Bool = false
    private var activeGreenThreshold: Double { precisionMode ? 2.0 : 3.0 }
    private let yellowThreshold: Double = 6.0
    
    private let heightToleranceInches: Double = 1.0
    
    private let holdSeconds: Double = 1.25
    @State private var holdStart: Date?
    @State private var holdProgress: Double = 0.0
    @State private var holdTimer: Timer?
    
    // ✅ NEW: keep reference so we can invalidate on disappear
    @State private var loopTimer: Timer?
    
    // ✅ NEW: prevent multiple transitions (common crash cause)
    @State private var didAdvanceToCapture = false
    
    enum Mode {
        case height
        case fallbackManual
        case level
    }
    
    var body: some View {
        ZStack {
            ARFloorViewRepresentable(floorManager: floorManager)
                .ignoresSafeArea()
            
            VStack(spacing: 12) {
                header
                
                Spacer()
                
                if mode == .height || mode == .fallbackManual {
                    heightCard
                }
                
                if mode == .level {
                    levelCard
                }
                
                Spacer()
                
                Button(action: continueTapped) {
                    Text(continueTitle)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canContinue)
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            didAdvanceToCapture = false
            levelingManager.startMonitoring()
            startLoop()
        }
        .onDisappear {
            // ✅ Critical: stop timers so they don’t keep mutating session after transition
            stopLoop()
            stopHold()
            levelingManager.stopMonitoring()
            
            // Extra safety: stop AR session
            floorManager.stop()
        }
        .onChange(of: floorManager.deviceHeightFromFloor) { _, newMeters in
            currentLensHeightInches = newMeters * 39.3701
        }
    }
    
    private var header: some View {
        VStack(spacing: 6) {
            Text(titleText)
                .font(.title2).bold()
                .foregroundColor(.white)
            
            Text(subtitleText)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.9))
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(Color.black.opacity(0.7))
        .cornerRadius(12)
        .padding(.top, 60)
        .padding(.horizontal, 16)
    }
    
    private var titleText: String {
        switch mode {
        case .height: return "Tripod Height"
        case .fallbackManual: return "Tripod Height (Manual)"
        case .level: return "Bubble Level (Upright)"
        }
    }
    
    private var subtitleText: String {
        switch mode {
        case .height:
            return "Adjust the tripod so the REAR camera lens is centered at your navel height."
        case .fallbackManual:
            return "Floor detection wasn’t stable. Set the tripod height manually using the target value."
        case .level:
            return "Center the bubble to keep the phone upright (vertical). Standard mode is forgiving; Precision mode is stricter."
        }
    }
    
    private var heightCard: some View {
        VStack(spacing: 12) {
            Text("Target lens height (navel)")
                .font(.headline)
                .foregroundColor(.white)
            
            Text(formatFeetInches(targetLensHeightInches))
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(.white)
            
            Divider().overlay(Color.white.opacity(0.25))
            
            if floorManager.floorDetected {
                Text("Measured lens height")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.9))
                
                Text(formatFeetInches(currentLensHeightInches))
                    .font(.title2).bold()
                    .foregroundColor(.white)
                
                Text(heightGuidanceText)
                    .font(.headline)
                    .foregroundColor(isAtCorrectHeight ? .green : .yellow)
                
                if mode == .height && isAtCorrectHeight {
                    ProgressView(value: holdProgress)
                        .padding(.top, 6)
                }
            } else {
                Text("Detecting floor…")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))
                
                if mode == .fallbackManual {
                    Text("Manual mode: set tripod to \(formatFeetInches(targetLensHeightInches)) then continue.")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                }
            }
        }
        .padding()
        .background(Color.black.opacity(0.7))
        .cornerRadius(14)
        .padding(.horizontal, 16)
    }
    
    private var levelCard: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Level the phone upright")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Spacer()
                
                Toggle(isOn: $precisionMode) {
                    Text("Precision")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.9))
                }
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel("Precision mode")
            }
            
            BubbleLevelView(
                pitch: levelingManager.pitch,
                roll: levelingManager.roll,
                greenThreshold: activeGreenThreshold,
                yellowThreshold: yellowThreshold,
                maxDisplayed: 12.0
            )
            
            if isLevel {
                ProgressView(value: holdProgress)
                    .padding(.top, 6)
            } else {
                Text(levelGuidanceText)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .padding()
        .background(Color.black.opacity(0.7))
        .cornerRadius(14)
        .padding(.horizontal, 16)
    }
    
    private var targetLensHeightInches: Double {
        session.userProfile?.targetLensHeightInches ?? 0
    }
    
    private var isAtCorrectHeight: Bool {
        guard floorManager.floorDetected, targetLensHeightInches > 0 else { return false }
        return abs(targetLensHeightInches - currentLensHeightInches) <= heightToleranceInches
    }
    
    private var isLevel: Bool {
        max(abs(levelingManager.pitch), abs(levelingManager.roll)) <= activeGreenThreshold
    }
    
    private var heightGuidanceText: String {
        let diff = targetLensHeightInches - currentLensHeightInches
        if abs(diff) <= heightToleranceInches { return "Perfect height. Hold still…" }
        return diff > 0 ? "Raise tripod slightly" : "Lower tripod slightly"
    }
    
    private var levelGuidanceText: String {
        let mag = max(abs(levelingManager.pitch), abs(levelingManager.roll))
        if mag <= yellowThreshold { return "Almost there. Small adjustments." }
        return "Adjust the tripod head until the bubble reaches center."
    }
    
    private var continueTitle: String {
        switch mode {
        case .height, .fallbackManual: return "Next: Bubble Level"
        case .level: return "Start Capture"
        }
    }
    
    private var canContinue: Bool {
        switch mode {
        case .height: return isAtCorrectHeight
        case .fallbackManual: return true
        case .level: return isLevel
        }
    }
    
    private func continueTapped() {
        switch mode {
        case .height, .fallbackManual:
            mode = .level
            stopHold()
        case .level:
            finalizeSetupAndStartCapture()
        }
    }
    
    private func finalizeSetupAndStartCapture() {
        // ✅ prevent multiple rapid calls from timers
        guard !didAdvanceToCapture else { return }
        didAdvanceToCapture = true
        
        guard let profile = session.userProfile else {
            didAdvanceToCapture = false
            session.currentStage = .onboarding
            return
        }
        
        let target = profile.targetLensHeightInches
        let measured = floorManager.floorDetected ? currentLensHeightInches : target
        
        session.setupBaseline = SetupBaseline(
            targetLensHeightInches: target,
            measuredLensHeightInches: measured,
            pitch: levelingManager.pitch,
            roll: levelingManager.roll,
            createdAt: Date()
        )
        
        // ✅ stop loop + AR before starting capture
        stopLoop()
        stopHold()
        floorManager.stop()
        
        // ✅ delay avoids ARKit/AVCapture contention
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            session.currentStage = .bodyFrontAFrame
        }
    }
    
    private func startLoop() {
        // ✅ ensure only one loop timer exists
        stopLoop()
        
        loopTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
            // If we already advanced, don’t keep running this state machine
            if didAdvanceToCapture { return }
            
            switch mode {
            case .height:
                if floorManager.shouldShowFallback() && !floorManager.floorDetected {
                    mode = .fallbackManual
                    stopHold()
                    return
                }
                
                if isAtCorrectHeight { startHold() } else { stopHold() }
                
                if holdProgress >= 1.0 {
                    stopHold()
                    mode = .level
                }
                
            case .fallbackManual:
                stopHold()
                
            case .level:
                if isLevel { startHold() } else { stopHold() }
                
                if holdProgress >= 1.0 {
                    stopHold()
                    finalizeSetupAndStartCapture()
                }
            }
        }
    }
    
    private func stopLoop() {
        loopTimer?.invalidate()
        loopTimer = nil
    }
    
    private func startHold() {
        if holdTimer != nil { return }
        holdStart = Date()
        holdProgress = 0
        
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            guard let start = holdStart else { return }
            let elapsed = Date().timeIntervalSince(start)
            holdProgress = min(1.0, elapsed / holdSeconds)
        }
    }
    
    private func stopHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        holdStart = nil
        holdProgress = 0
    }
    
    private func formatFeetInches(_ inches: Double) -> String {
        let total = max(0, inches)
        let ft = Int(total / 12.0)
        let inch = Int(round(total.truncatingRemainder(dividingBy: 12.0)))
        return "\(ft) ft \(inch) in"
    }
}
