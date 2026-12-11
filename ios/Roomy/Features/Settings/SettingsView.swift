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
                        } else if let renews = model.store.renewsOn, plan != .lifetime {
                            LabeledContent(model.store.willAutoRenew ? "Renews" : "Ends",
                                           value: renews.formatted(date: .abbreviated, time: .omitted))
                        }
                        if plan != .lifetime, !model.store.isFamilyShared {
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
                        LabeledContent("Free smart picks left today", value: "\(model.remaining(.smartGroup))")
                        LabeledContent("Free compressions left today", value: "\(model.remaining(.compression))")
                    }
                    Button("Restore purchases") { Task { await model.store.restore() } }
                }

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
                    LabeledContent("Kept forever", value: "\(model.keepForever.count)")
                    if !model.keepForever.isEmpty {
                        Button("Let Roomy suggest them again", role: .destructive) { confirmClearKeep = true }
                    }
                    Button("Scan again") { model.scan(force: true) }
                } header: { Text("Roomy") } footer: {
                    Text("Favourites, hidden photos and anything you keep forever are never suggested.")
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
                    HStack(spacing: Spacing.s) {
                        RoomyMark().frame(width: 22, height: 22)
                        Text("Roomy \(Bundle.main.appVersion)").foregroundStyle(Color.roomyMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.roomyCanvas.ignoresSafeArea())
            .listRowSeparatorTint(Color.roomyLine)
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
    plan == .lifetime ? "Roomy Pro for life" : "Roomy Pro \(plan.name)"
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
            configuration.icon.foregroundStyle(Color.roomyMint)
            configuration.title
        }
        .font(.footnote)
        .padding(.top, Spacing.xs)
    }
}

/// A settings row with the same accent icon tile used across the app.
private struct SettingsRow: View {
    let icon: String
    let title: String
    var chevron = false
    var body: some View {
        HStack(spacing: Spacing.m) {
            IconTile(systemImage: icon, size: 30)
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
