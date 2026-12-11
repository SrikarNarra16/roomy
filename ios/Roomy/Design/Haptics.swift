import SwiftUI
import UIKit

/// Roomy's one haptic vocabulary. Every buzz in the app comes from here, so they all feel related.
///
/// - `tick`: selecting a photo, flipping a toggle, changing a choice.
/// - `press`: the soft give when a card or button goes down.
/// - `snap`: a swipe crossing the point where it will count.
/// - `commit`: a swipe decision landing.
/// - `success`: room made. A crisp tap, then the system success pattern.
/// - `warning`: something that needs a second look.
///
/// UIKit feedback generators follow the iPhone's own System Haptics setting, and the in-app
/// Haptics switch in Settings turns all of these off.
@MainActor
enum Haptics {
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true
    }

    private static let selection = UISelectionFeedbackGenerator()
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()

    static func tick() {
        guard enabled else { return }
        selection.selectionChanged()
        selection.prepare()
    }

    static func press() {
        guard enabled else { return }
        soft.impactOccurred(intensity: 0.55)
        soft.prepare()
    }

    static func snap() {
        guard enabled else { return }
        rigid.impactOccurred(intensity: 0.75)
        rigid.prepare()
    }

    static func commit() {
        guard enabled else { return }
        light.impactOccurred(intensity: 0.8)
        light.prepare()
    }

    static func success() {
        guard enabled else { return }
        rigid.impactOccurred(intensity: 0.6)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(90))
            guard enabled else { return }
            notify.notificationOccurred(.success)
        }
    }

    static func warning() {
        guard enabled else { return }
        notify.notificationOccurred(.warning)
    }

    /// Wakes the Taptic Engine ahead of a gesture, so the first buzz isn't late.
    static func prepare() {
        guard enabled else { return }
        selection.prepare(); soft.prepare(); rigid.prepare()
    }
}
