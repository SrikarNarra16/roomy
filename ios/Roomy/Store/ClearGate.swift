import SwiftUI

/// Something the person tried to clear before they had Roomy Pro.
struct PendingClear: Identifiable {
    let id = UUID()
    /// Shown under the paywall's title, like "Clear 24 screenshots and free 1.2 GB".
    let reason: String
    let action: () -> Void
}

extension View {
    /// Shows the plans when `pending` is set. If the person starts Pro or the free trial there, the clear
    /// they asked for carries on by itself, and iOS still asks before anything is deleted.
    func clearGate(_ pending: Binding<PendingClear?>) -> some View {
        modifier(ClearGateModifier(pending: pending))
    }
}

private struct ClearGateModifier: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var pending: PendingClear?
    @State private var resume: PendingClear?

    func body(content: Content) -> some View {
        content
            .sheet(item: $pending, onDismiss: {
                // Closed without buying: forget the clear, so nothing happens later by surprise.
                if !model.canClear { resume = nil }
            }) { item in
                PaywallView(reason: item.reason)
            }
            .onChange(of: pending?.id) { _, _ in
                if let pending { resume = pending }
            }
            .onChange(of: model.canClear) { was, now in
                guard now, !was, let next = resume else { return }
                resume = nil
                Task {
                    // Let the plans close before iOS shows its delete prompt.
                    try? await Task.sleep(for: .milliseconds(650))
                    next.action()
                }
            }
    }
}
