import StoreKit
import SwiftUI
import RoomyCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var showPaywall = false
    @State private var showManage = false
    @State private var showRefund = false
    @State private var confirmClearKeep = false
    @State private var addingSamples = false
    @State private var sampleMessage: String?
    @State private var infoPage: InfoPage?
    @State private var notificationsOff = false
    @AppStorage(Appearance.storageKey) private var appearance: Appearance = .system

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    if let plan = model.store.plan {
                        SettingsRow(icon: "checkmark.seal", title: proTitle(plan))
                        if let issue = model.store.renewalIssue {
                            Text(issueText(issue)).font(.footnote).foregroundStyle(Color.roomyDanger)
                            Button("Update payment") { showManage = true }
                        } else if let renews = model.store.renewsOn, plan.renews {
                            LabeledContent(model.store.willAutoRenew ? "Renews" : "Ends",
                                           value: renews.formatted(date: .abbreviated, time: .omitted))
                        }
                        if plan.renews, !model.store.isFamilyShared {
                            Button("Manage subscription") { showManage = true }
                        }
                        if !model.store.isFamilyShared, model.store.activeTransactionID != nil {
                            Button("Request a refund") { showRefund = true }
                        }
                    } else if model.store.renewalIssue == .billingRetry {
                        Text("Apple couldn't charge your card, so Roomy Pro is paused until the payment is fixed.")
                            .font(.footnote).foregroundStyle(Color.roomyDanger)
                        Button("Update payment") { showManage = true }
                    } else {
                        Button { showPaywall = true } label: {
                            SettingsRow(icon: "sparkles", title: "Get Roomy Pro", chevron: true)
                        }
                        if let trial = model.store.freeTrialLength {
                            LabeledContent("Free trial", value: trial)
                        }
                        LabeledContent("Free cleaning left", value: Format.bytes(model.freeCleaningLeft ?? 0))
                        Text("Scanning, your piles and the storage view are free, and so is your first \(Format.bytes(FreeAllowance.limit)) of cleaning. After that, clearing photos, compressing videos and making stills are part of Roomy Pro.")
                            .font(.footnote).foregroundStyle(Color.roomyMuted)
                    }
                    Button("Restore purchases") { Task { await model.store.restore() } }
                }

                Section {
                    AppearancePicker(selection: $appearance)
                        .listRowInsets(EdgeInsets(top: Spacing.m, leading: Spacing.m, bottom: Spacing.m, trailing: Spacing.m))
                } header: { Text("Appearance") } footer: {
                    Text("Automatic follows your \(Device.name)'s light and dark setting.")
                }

                Section {
                    AppIconPicker()
                        .listRowInsets(EdgeInsets(top: Spacing.m, leading: Spacing.m, bottom: Spacing.m, trailing: Spacing.m))
                } header: { Text("App icon") }

                Section {
                    LabeledContent("Room made with Roomy", value: Format.bytes(model.totalFreed))
                    LabeledContent("Photo library", value: Format.bytes(max(model.result.libraryBytes, 0)))
                    LabeledContent("Current streak", value: "\(model.currentStreak) days")
                }

                Section {
                    Picker("Cloud storage", selection: $model.cloudProvider) {
                        Text("iCloud").tag("iCloud")
                        Text("Google One").tag("Google")
                    }
                    .onChange(of: model.cloudProvider) { _, _ in Haptics.tick() }
                    let plan = CloudPlans.planFor(usedBytes: max(model.result.libraryBytes, 0), plans: model.cloudPlans)
                    LabeledContent("Your photos need", value: plan.name)
                    if let saving = CloudPlans.saving(usedBytes: max(model.result.libraryBytes, 0),
                                                      freedBytes: model.reclaimable, plans: model.cloudPlans) {
                        Text("If you clear what Roomy found, your photos would fit in \(saving.after.name) instead of \(saving.before.name).")
                            .font(.footnote).foregroundStyle(Color.roomyMuted)
                    }
                } header: { Text("Cloud bill check") } footer: {
                    Text("Based on the size of your photo library on this \(Device.name). Other files in your cloud aren't counted.")
                }

                Section {
                    Toggle(isOn: $model.hapticsOn) {
                        SettingsRow(icon: "iphone.radiowaves.left.and.right", title: "Haptics")
                    }
                    .onChange(of: model.hapticsOn) { _, _ in Haptics.tick() }
                    Toggle(isOn: Binding(get: { model.tidyReminderOn }, set: { on in
                        Haptics.tick()
                        Task { if !(await model.setTidyReminder(on)) { notificationsOff = true } }
                    })) {
                        SettingsRow(icon: "sparkles", title: "Sunday tidy reminder")
                    }
                    LabeledContent("Kept forever", value: "\(model.keepForever.count)")
                    if !model.keepForever.isEmpty {
                        Button("Let Roomy suggest them again", role: .destructive) { confirmClearKeep = true }
                    }
                    Button("Scan again") { model.scan(force: true) }
                } header: { Text("Roomy") } footer: {
                    Text("The Sunday reminder comes at 10 in the morning and is set on your \(Device.name). Favourites, hidden photos and anything you keep forever are never suggested.")
                }
                .alert("Notifications are off", isPresented: $notificationsOff) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("To get the Sunday reminder, allow notifications for Roomy in Settings, then turn it on again.")
                }

                #if DEBUG
                Section {
                    Button {
                        Task {
                            addingSamples = true
                            do {
                                let added = try await SampleLibrary.addSamples()
                                sampleMessage = "Added \(added) sample photos. Scanning again."
                                model.scan(force: true)
                            } catch {
                                sampleMessage = "Couldn't add sample photos: \(error.localizedDescription)"
                            }
                            addingSamples = false
                        }
                    } label: {
                        HStack {
                            SettingsRow(icon: "photo.badge.plus", title: "Add sample photos")
                            if addingSamples { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(addingSamples)
                    if let sampleMessage {
                        Text(sampleMessage).font(.footnote).foregroundStyle(Color.roomyMuted)
                    }
                } header: { Text("Testing") } footer: {
                    Text("Adds look-alike sets, blurry and dark shots, and memories from today in past years. Only in test builds.")
                }
                #endif

                Section {
                    ForEach(InfoPage.allCases) { page in
                        Button { infoPage = page } label: {
                            SettingsRow(icon: page.icon, title: page.title, chevron: true)
                        }
                    }
                } header: { Text("Privacy and help") } footer: {
                    Label("Everything happens on your \(Device.name). Roomy has no accounts or servers and collects no data.",
                          systemImage: "lock.fill")
                        .labelStyle(FootnoteLabelStyle())
                }

                Section {
                    VStack(spacing: Spacing.xs) {
                        RoomyWordmark(markSize: 20, font: .system(.headline, design: .serif))
                        Text("Version \(Bundle.main.appVersion)").font(.footnote).foregroundStyle(Color.roomyMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.roomyCanvas.ignoresSafeArea())
            .listRowSeparatorTint(Color.roomyLine)
            .tint(Color.roomyLink)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(item: $infoPage) { InfoSheet(page: $0) }
            .manageSubscriptionsSheet(isPresented: $showManage)
            .refundRequestSheet(for: model.store.activeTransactionID ?? 0, isPresented: $showRefund) { _ in
                Task { await model.store.refresh() }
            }
            .confirmationDialog("Roomy will start suggesting these \(model.keepForever.count) items again.",
                                isPresented: $confirmClearKeep, titleVisibility: .visible) {
                Button("Suggest them again", role: .destructive) { model.clearKeepForever() }
            }
        }
    }
}

private func proTitle(_ plan: ProPlan) -> String {
    switch plan {
    case .lifetime: "Roomy Pro for life"
    case .familyLifetime: "Roomy Family for life"
    default: plan.title
    }
}

private func issueText(_ issue: Store.RenewalIssue) -> String {
    switch issue {
    case .gracePeriod(let until):
        let date = until.map { " until \($0.formatted(date: .abbreviated, time: .omitted))" } ?? ""
        return "Apple couldn't charge your card. Pro keeps working\(date) while you update it."
    case .billingRetry:
        return "Apple couldn't charge your card, so Roomy Pro is paused until the payment is fixed."
    }
}

/// Icon on the first line of text, so a two-line footer doesn't leave the icon floating in the middle.
private struct FootnoteLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon.foregroundStyle(Color.roomyMuted)
            configuration.title
        }
        .font(.footnote)
        .padding(.top, Spacing.xs)
    }
}

/// A settings row with the same plain icon used across the app.
private struct SettingsRow: View {
    let icon: String
    let title: String
    var chevron = false
    var body: some View {
        HStack(spacing: RowLink.gap) {
            IconTile(systemImage: icon)
            Text(title).font(.body).foregroundStyle(Color.roomyInk)
                .fixedSize(horizontal: false, vertical: true)
            if chevron {
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.roomyTertiary)
            }
        }
    }
}

extension Bundle {
    var appVersion: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

/// Three small pictures of the app, one for each appearance. Tap one to switch; the whole app cross-fades.
private struct AppearancePicker: View {
    @Binding var selection: Appearance
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Side by side normally; one above the other at the largest text sizes, so the names never squeeze.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.l))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.m))
        layout {
            ForEach(Appearance.allCases) { option in
                Button {
                    guard selection != option else { return }
                    Haptics.tick()
                    selection = option
                } label: {
                    VStack(spacing: Spacing.s) {
                        AppearanceThumb(option: option)
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(selection == option ? Color.roomyInk : Color.roomyLine,
                                              lineWidth: selection == option ? 2 : 1))
                        Text(option.title).font(.footnote.weight(.medium)).foregroundStyle(Color.roomyInk)
                        Image(systemName: selection == option ? "checkmark.circle.fill" : "circle")
                            .font(.body)
                            .foregroundStyle(selection == option ? Color.roomyInk : Color.roomyTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(selection == option ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}

/// A tiny drawing of the home screen in fixed light or dark colours, so each choice shows what it looks like.
private struct AppearanceThumb: View {
    let option: Appearance

    var body: some View {
        ZStack {
            switch option {
            case .light: Mini(dark: false)
            case .dark: Mini(dark: true)
            case .system:
                Mini(dark: false)
                Mini(dark: true).mask {
                    GeometryReader { geo in
                        Path { p in
                            p.move(to: CGPoint(x: geo.size.width, y: 0))
                            p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                            p.addLine(to: CGPoint(x: 0, y: geo.size.height))
                            p.closeSubpath()
                        }
                    }
                }
            }
        }
        .frame(height: 76)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }

    private struct Mini: View {
        let dark: Bool
        var body: some View {
            let canvas = Color(hex: dark ? 0x0B0B0C : 0xF6F6F3)
            let surface = Color(hex: dark ? 0x161617 : 0xFFFFFF)
            let ink = Color(hex: dark ? 0xF2F2EF : 0x141414)
            VStack(alignment: .leading, spacing: 5) {
                Capsule().fill(ink.opacity(0.85)).frame(width: 26, height: 5)
                Capsule().fill(ink.opacity(0.3)).frame(width: 40, height: 4)
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(surface)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color(hex: 0x0E9B7B)).frame(width: 18, height: 4).padding(.leading, 6)
                    }
                    .frame(height: 22)
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(canvas)
        }
    }
}

/// Picks the Home Screen icon: the current mark, or the classic one it replaced.
/// iOS shows its own short alert after the change; that alert can't be turned off.
private struct AppIconPicker: View {
    private struct Choice: Identifiable {
        let id: String
        let iconName: String?
        let preview: String
        let title: String
    }

    private let choices = [
        Choice(id: "roomy", iconName: nil, preview: "IconPreviewNew", title: "Roomy"),
        Choice(id: "classic", iconName: "AppIconClassic", preview: "IconPreviewClassic", title: "Classic"),
    ]
    @State private var current: String?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(spacing: Spacing.l) {
                ForEach(choices) { choice in
                    let selected = current == choice.iconName
                    Button {
                        set(choice)
                    } label: {
                        VStack(spacing: Spacing.s) {
                            Image(choice.preview)
                                .resizable()
                                .frame(width: 60, height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
                                .padding(3)
                                .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                                    .strokeBorder(selected ? Color.roomyInk : .clear, lineWidth: 2))
                            Text(choice.title).font(.footnote.weight(.medium)).foregroundStyle(Color.roomyInk)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(scale: 0.95))
                    .accessibilityLabel("\(choice.title) icon")
                    .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                }
                Spacer(minLength: 0)
            }
            .animation(.roomySnappy, value: current)
            .onAppear { current = UIApplication.shared.alternateIconName }
            if failed {
                Text("The icon couldn't change just now. Try again in a moment.")
                    .font(.footnote).foregroundStyle(Color.roomyMuted)
            }
        }
    }

    private func set(_ choice: Choice) {
        guard choice.iconName != current, UIApplication.shared.supportsAlternateIcons else { return }
        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(choice.iconName)
                current = choice.iconName
                failed = false
            } catch {
                failed = true
            }
        }
    }
}
