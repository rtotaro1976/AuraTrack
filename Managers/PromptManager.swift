import Foundation
import AVFoundation
import UIKit

final class PromptManager: ObservableObject {
    enum Priority: Int {
        case critical = 3   // permissions, hard failures
        case guidance = 2   // distance/pose/lighting instructions
        case confirm  = 1   // “locked”, “captured”
        case debug    = 0
    }
    
    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenAt: Date = .distantPast
    private var lastPhrase: String = ""
    private let minInterval: TimeInterval = 1.2
    
    func speak(_ text: String, priority: Priority = .guidance, force: Bool = false) {
        let now = Date()
        let tooSoon = now.timeIntervalSince(lastSpokenAt) < minInterval
        let repeated = (text == lastPhrase)
        
        if !force {
            if tooSoon { return }
            if repeated && priority.rawValue <= Priority.guidance.rawValue { return }
        }
        
        lastSpokenAt = now
        lastPhrase = text
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.50
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(utterance)
    }
    
    func hapticSuccess() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    
    func hapticWarning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
    
    func hapticError() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
