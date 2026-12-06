import AVFoundation
import Foundation
import UIKit

@MainActor
public final class iOSAlertService {
    public static let shared = iOSAlertService()

    private var audioPlayer: AVAudioPlayer?
    private let feedback = UINotificationFeedbackGenerator()

    private init() {}

    public func playAlert(_ event: AlertEvent, mode: AlertMode) {
        if mode.includesHaptic {
            feedback.prepare()
            switch event {
            case .standReminder, .snoozeReminder:
                feedback.notificationOccurred(.warning)
            case .standComplete:
                feedback.notificationOccurred(.success)
            }
        }

        if mode.includesSound {
            let name = (event == .standComplete) ? "stand_complete" : "stand_reminder"
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
                try session.setActive(true)
                let player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                player.play()
                self.audioPlayer = player
            } catch {
                // Ignore playback errors in simulator or muted audio routes.
            }
        }
    }
}
