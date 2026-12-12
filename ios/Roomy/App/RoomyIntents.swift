import AppIntents
import RoomyCore

// Siri, Spotlight and the Shortcuts app. Each one opens Roomy at the right screen; nothing is ever
// deleted from a shortcut, because deleting always needs the iPhone's own confirmation in the app.

enum CleanupPile: String, AppEnum {
    case lookAlikes, blurry, screenshots, oldScreenshots, bigVideos, livePhotos, forwards

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Cleanup pile"
    static var caseDisplayRepresentations: [CleanupPile: DisplayRepresentation] = [
        .lookAlikes: DisplayRepresentation(title: "Look-alikes", image: .init(systemName: "square.on.square")),
        .blurry: DisplayRepresentation(title: "Blurry photos", image: .init(systemName: "camera.aperture")),
        .screenshots: DisplayRepresentation(title: "Screenshots", image: .init(systemName: "iphone")),
        .oldScreenshots: DisplayRepresentation(title: "Old screenshots", image: .init(systemName: "clock.badge.xmark")),
        .bigVideos: DisplayRepresentation(title: "Big videos", image: .init(systemName: "video")),
        .livePhotos: DisplayRepresentation(title: "Live Photos", image: .init(systemName: "livephoto")),
        .forwards: DisplayRepresentation(title: "Forwards", image: .init(systemName: "bubble.left.and.text.bubble.right")),
    ]

    var kind: PileKind {
        switch self {
        case .lookAlikes: .similar
        case .blurry: .blurry
        case .screenshots: .screenshots
        case .oldScreenshots: .expiredScreenshots
        case .bigVideos: .largeVideos
        case .livePhotos: .livePhotos
        case .forwards: .forwards
        }
    }
}

struct OpenPileIntent: AppIntent {
    static var title: LocalizedStringResource = "Clean up a pile"
    static var description = IntentDescription("Opens Roomy at one of its cleanup piles, ready for you to review.")
    static var openAppWhenRun = true

    @Parameter(title: "Pile", default: .screenshots)
    var pile: CleanupPile

    init() {}
    init(pile: CleanupPile) { self.pile = pile }

    static var parameterSummary: some ParameterSummary {
        Summary("Clean up \(\.$pile)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        LinkRouter.shared.pending = .pile(pile.kind.slug)
        return .result()
    }
}

struct OpenOnThisDayIntent: AppIntent {
    static var title: LocalizedStringResource = "Swipe through On this day"
    static var description = IntentDescription("Opens the swipe deck of photos taken on today's date in past years.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        LinkRouter.shared.pending = .onThisDay
        return .result()
    }
}

struct RoomyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenPileIntent(pile: .screenshots),
                    phrases: ["Clean my screenshots in \(.applicationName)",
                              "Clean up screenshots with \(.applicationName)"],
                    shortTitle: "Clean screenshots",
                    systemImageName: "iphone")
        AppShortcut(intent: OpenPileIntent(),
                    phrases: ["Clean up \(\.$pile) in \(.applicationName)",
                              "Show my \(\.$pile) in \(.applicationName)"],
                    shortTitle: "Clean up a pile",
                    systemImageName: "square.stack")
        AppShortcut(intent: ScanNowIntent(),
                    phrases: ["Scan my photos with \(.applicationName)",
                              "Find room with \(.applicationName)"],
                    shortTitle: "Scan photos",
                    systemImageName: "arrow.clockwise")
        AppShortcut(intent: OpenOnThisDayIntent(),
                    phrases: ["Show On this day in \(.applicationName)",
                              "Open my memories in \(.applicationName)"],
                    shortTitle: "On this day",
                    systemImageName: "calendar")
    }
}
