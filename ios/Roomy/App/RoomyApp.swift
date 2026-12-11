import SwiftUI

@main
struct RoomyApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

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
                    model.refreshAccess()
                    if model.hasOnboarded { model.scan() }
                }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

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
    }
}

/// Shown when photo access is off. Roomy can't do anything without it, so explain and link to Settings.
struct AccessDeniedView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            IconTile(systemImage: "photo.on.rectangle", size: 88)
            VStack(spacing: Spacing.s) {
                Text("Roomy needs your photos to help")
                    .font(.roomyTitle2).foregroundStyle(Color.roomyInk).multilineTextAlignment(.center)
                Text("Photo access is turned off. Everything Roomy does happens on your iPhone, and nothing is deleted unless you confirm it.")
                    .foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
            }
            Spacer()
            PrimaryButton(title: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
        .padding(Spacing.l)
    }
}
