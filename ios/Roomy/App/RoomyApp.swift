import SwiftUI

@main
struct RoomyApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Widget buttons open Roomy and hand their request to the same router as links and Siri.
        IntentInbox.connect { LinkRouter.shared.pending = $0 }
        // A tapped Sunday tidy reminder opens the tidy.
        NotificationRouter.shared.connect()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(.roomyLink)
                .onOpenURL { url in
                    if let link = RoomyLink(url: url) { LinkRouter.shared.pending = link }
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    AppearanceController.apply(.saved, animated: false)
                    IntentInbox.collect()
                    model.becameActive()
                }
        }
        .commands { RoomyCommands() }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    var body: some View {
        Group {
            if !model.hasOnboarded {
                OnboardingView()
            } else if model.access == .denied {
                AccessDeniedView()
            } else {
                HomeView()
            }
        }
        .animation(.roomySpring, value: model.hasOnboarded)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .onAppear { AppearanceController.apply(appearance, animated: false) }
        .onChange(of: appearance) { _, new in AppearanceController.apply(new, animated: true) }
    }
}

/// Puts the Light, Dark or Automatic choice on every window, so sheets, alerts and the keyboard follow it too.
/// Done on the window rather than with `preferredColorScheme`, which doesn't always let go when set back to Automatic.
@MainActor
enum AppearanceController {
    static func apply(_ appearance: Appearance, animated: Bool) {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        for window in windows where window.overrideUserInterfaceStyle != appearance.interfaceStyle {
            if animated {
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
                    window.overrideUserInterfaceStyle = appearance.interfaceStyle
                }
            } else {
                window.overrideUserInterfaceStyle = appearance.interfaceStyle
            }
        }
    }
}

/// Shown when photo access is off. Roomy can't do anything without it, so explain and link to Settings.
struct AccessDeniedView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            RoomyWordmark()
            Spacer()
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Roomy needs your photos to help")
                    .font(.roomyEditorial).foregroundStyle(Color.roomyInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Photo access is turned off. Everything Roomy does happens on your \(Device.name), and nothing is deleted unless you confirm it.")
                    .foregroundStyle(Color.roomyMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            PrimaryButton(title: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
        .padding(Spacing.l)
        .readableWidth(Layout.sheetWidth)
    }
}
