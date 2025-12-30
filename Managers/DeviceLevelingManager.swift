import CoreMotion
import Combine
import AVFoundation

@MainActor
final class DeviceLevelingManager: NSObject, ObservableObject {
    
    // Signed angles in degrees:
    // 0 = perfectly upright (vertical)
    // roll:  + = right side low (bubble moves right), - = left side low
    // pitch: + = top of phone leaning toward user, - = top leaning away from user
    @Published var pitch: Double = 0.0
    @Published var roll: Double = 0.0
    @Published var yaw: Double = 0.0
    @Published var isLevel: Bool = false
    
    private let motionManager = CMMotionManager()
    private let speechSynthesizer = AVSpeechSynthesizer()
    
    // MARK: - Tuning
    private let updateInterval: TimeInterval = 0.05 // 20 Hz
    private let alpha: Double = 0.18                // EMA smoothing
    private let deadZone: Double = 0.10             // degrees
    
    // Enter/exit thresholds (hysteresis)
    private let enterTol: Double = 3.0
    private let exitTol: Double  = 4.5
    
    private let stableHoldSeconds: TimeInterval = 0.5
    private var stableSince: Date?
    
    private var lastWarningTime: Date?
    private let warningInterval: TimeInterval = 3.0
    
    // Filter state
    private var fPitch: Double = 0
    private var fRoll: Double = 0
    private var fYaw: Double = 0
    
    private var lastPitch: Double = 0
    private var lastRoll: Double = 0
    private var lastYaw: Double = 0
    
    override init() {
        super.init()
        setupMotion()
    }
    
    func startMonitoring() {
        if !motionManager.isDeviceMotionActive {
            setupMotion()
        }
    }
    
    func stopMonitoring() {
        motionManager.stopDeviceMotionUpdates()
    }
    
    private func setupMotion() {
        guard motionManager.isDeviceMotionAvailable else {
            print("Device motion not available")
            return
        }
        
        motionManager.deviceMotionUpdateInterval = updateInterval
        
        let frames = CMMotionManager.availableAttitudeReferenceFrames()
        let frame: CMAttitudeReferenceFrame =
        frames.contains(.xArbitraryCorrectedZVertical) ? .xArbitraryCorrectedZVertical : .xArbitraryZVertical
        
        motionManager.startDeviceMotionUpdates(using: frame, to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.handle(motion: motion)
        }
    }
    
    private func handle(motion: CMDeviceMotion) {
        let g = motion.gravity
        
        // Signed roll: + = right side low
        let rollMag = atan2(abs(g.z), max(0.0001, abs(g.x))) * 180.0 / .pi
        let rollSigned = (g.x >= 0 ? +rollMag : -rollMag)
        
        // Signed pitch: + = top toward user, - = top away from user
        let pitchMag = atan2(abs(g.z), max(0.0001, abs(g.y))) * 180.0 / .pi
        let pitchSigned = (g.y >= 0 ? +pitchMag : -pitchMag)
        
        // Yaw from attitude (optional)
        let yawRaw = motion.attitude.yaw * 180.0 / .pi
        
        // Dead-zone (pre-filter)
        let dzPitch = deadZoneClamp(new: pitchSigned, old: lastPitch)
        let dzRoll  = deadZoneClamp(new: rollSigned,  old: lastRoll)
        let dzYaw   = deadZoneClamp(new: yawRaw,       old: lastYaw)
        
        lastPitch = dzPitch
        lastRoll  = dzRoll
        lastYaw   = dzYaw
        
        // EMA smoothing
        fPitch = ema(new: dzPitch, old: fPitch)
        fRoll  = ema(new: dzRoll,  old: fRoll)
        fYaw   = ema(new: dzYaw,   old: fYaw)
        
        pitch = fPitch
        roll  = fRoll
        yaw   = fYaw
        
        updateIsLevel()
    }
    
    private func updateIsLevel() {
        let wasLevel = isLevel
        let magnitude = max(abs(pitch), abs(roll))
        
        let enterOK = magnitude <= enterTol
        let exitOK  = magnitude <= exitTol
        
        if !wasLevel {
            if enterOK {
                if stableSince == nil { stableSince = Date() }
                if Date().timeIntervalSince(stableSince!) >= stableHoldSeconds {
                    isLevel = true
                    stableSince = nil
                    speak("Phone is upright")
                }
            } else {
                stableSince = nil
            }
        } else {
            if !exitOK {
                isLevel = false
                stableSince = nil
                provideGuidanceThrottled()
            }
        }
    }
    
    private func provideGuidanceThrottled() {
        if let last = lastWarningTime,
           Date().timeIntervalSince(last) < warningInterval {
            return
        }
        
        var msg = ""
        
        if abs(pitch) > exitTol {
            if pitch > 0 {
                msg += "Tilt the top slightly away from you. "
            } else {
                msg += "Tilt the top slightly toward you. "
            }
        }
        
        if abs(roll) > exitTol {
            if roll > 0 {
                msg += "Lower the left side, raise the right side. "
            } else {
                msg += "Lower the right side, raise the left side. "
            }
        }
        
        if msg.isEmpty {
            msg = "Adjust the tripod head to center the bubble."
        }
        
        speak(msg)
        lastWarningTime = Date()
    }
    
    private func speak(_ text: String) {
        if speechSynthesizer.isSpeaking { return }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        u.rate = 0.5
        speechSynthesizer.speak(u)
    }
    
    private func ema(new: Double, old: Double) -> Double {
        old + alpha * (new - old)
    }
    
    private func deadZoneClamp(new: Double, old: Double) -> Double {
        abs(new - old) < deadZone ? old : new
    }
}
