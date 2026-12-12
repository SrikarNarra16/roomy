import SwiftUI

/// Something the person tried to clear that's bigger than what's left of the free 1 GB.
struct PendingClear: Identifiable {
    /// Clearing only what still fits in the free allowance.
    struct Partial {
        let title: String
        let action: () -> Void
    }

    let id = UUID()
    /// Shown under the paywall's title, like "Clear 24 screenshots and free 1.2 GB."
    let reason: String
    var partial: Partial?
    let action: () -> Void
}

extension View {
    /// Shows the plans when `pending` is set. If the person starts Pro or the free trial there, the clear
    /// they asked for carries on by itself, and iOS still asks before anything is deleted. If some of the free
    /// 1 GB is left, the plans also offer to clear just what fits in it.
    func clearGate(_ pending: Binding<PendingClear?>) -> some View {
        modifier(ClearGateModifier(pending: pending))
    }
}

private struct ClearGateModifier: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var pending: PendingClear?
    @State private var resume: PendingClear?
    /// The free part of a clear, run once the plans have closed.
    @State private var runFree: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .sheet(item: $pending, onDismiss: {
                // Closed without buying: forget the clear, so nothing happens later by surprise.
                if !model.hasPlan { resume = nil }
                if let free = runFree { runFree = nil; carryOn(free) }
            }) { item in
                PaywallView(reason: item.reason, freeChoice: item.partial.map { partial in
                    (title: partial.title, action: { resume = nil; runFree = partial.action; pending = nil })
                })
            }
            .onChange(of: pending?.id) { _, _ in
                if let pending { resume = pending }
            }
            .onChange(of: model.hasPlan) { was, now in
                guard now, !was, let next = resume else { return }
                resume = nil
                carryOn(next.action)
            }
    }

    private func carryOn(_ action: @escaping () -> Void) {
        Task {
            // Let the plans close before iOS shows its delete prompt.
            try? await Task.sleep(for: .milliseconds(650))
            action()
        }
    }
}
