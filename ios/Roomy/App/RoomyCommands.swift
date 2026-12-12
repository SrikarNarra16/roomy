import SwiftUI
import RoomyCore

/// What the home screen can do from the keyboard and, on iPadOS 26, from the menu bar.
/// The home screen publishes these for its window, so each window in Stage Manager acts on itself.
struct HomeActions {
    let scan: () -> Void
    let settings: () -> Void
    let storage: () -> Void
    let open: (Route) -> Void
}

private struct HomeActionsKey: FocusedValueKey {
    typealias Value = HomeActions
}

extension FocusedValues {
    var homeActions: HomeActions? {
        get { self[HomeActionsKey.self] }
        set { self[HomeActionsKey.self] = newValue }
    }
}

/// Keyboard shortcuts for iPad (hold Command to see them) and the iPadOS menu bar.
struct RoomyCommands: Commands {
    @FocusedValue(\.homeActions) private var actions

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { actions?.settings() }
                .keyboardShortcut(",", modifiers: .command)
                .disabled(actions == nil)
        }
        CommandMenu("Library") {
            Group {
            Button("Scan Again") { actions?.scan() }
                .keyboardShortcut("r", modifiers: .command)
            Button("Storage") { actions?.storage() }
                .keyboardShortcut("i", modifiers: .command)
            Divider()
            Button("Look-alikes") { actions?.open(.groups) }
                .keyboardShortcut("1", modifiers: .command)
            Button("Blurry and Dark") { actions?.open(.pile(.blurry)) }
                .keyboardShortcut("2", modifiers: .command)
            Button("Screenshots") { actions?.open(.pile(.screenshots)) }
                .keyboardShortcut("3", modifiers: .command)
            Button("Old Screenshots") { actions?.open(.pile(.expiredScreenshots)) }
                .keyboardShortcut("4", modifiers: .command)
            Button("Big Videos") { actions?.open(.pile(.largeVideos)) }
                .keyboardShortcut("5", modifiers: .command)
            Button("Live Photos") { actions?.open(.pile(.livePhotos)) }
                .keyboardShortcut("6", modifiers: .command)
            Button("Forwards") { actions?.open(.pile(.forwards)) }
                .keyboardShortcut("7", modifiers: .command)
            Divider()
            Button("On This Day") { actions?.open(.deck(.onThisDay)) }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Time Machine") { actions?.open(.months) }
                .keyboardShortcut("t", modifiers: [.command, .shift])
            }
            .disabled(actions == nil)
        }
    }
}
