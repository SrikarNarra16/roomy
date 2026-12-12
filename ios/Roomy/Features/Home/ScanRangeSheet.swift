import SwiftUI
import RoomyCore

/// Picks which photos Roomy scans, by when they were taken: a preset or any two dates.
struct ScanRangeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var custom: Bool
    @State private var start: Date
    @State private var end: Date

    init(current: ScanRange) {
        let now = Date()
        if case .custom(let a, let b) = current {
            let last = min(max(a, b), now)
            _custom = State(initialValue: true)
            _start = State(initialValue: min(min(a, b), last))
            _end = State(initialValue: last)
        } else {
            _custom = State(initialValue: false)
            _start = State(initialValue: Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now)
            _end = State(initialValue: now)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(ScanRange.presets, id: \.self) { range in
                        Button { pick(range) } label: {
                            row(range.title(), selected: !custom && model.scanRange == range)
                        }
                    }
                    Button {
                        Haptics.tick()
                        withAnimation(.roomySnappy) { custom = true }
                    } label: {
                        row("Custom dates", selected: custom)
                    }
                } footer: {
                    Text("A shorter range scans faster. Piles, counts and your year in photos only include photos taken in this range.")
                }

                if custom {
                    Section {
                        DatePicker("From", selection: $start, in: ...end, displayedComponents: .date)
                        DatePicker("To", selection: $end, in: start...max(start, Date()), displayedComponents: .date)
                    }
                    Section {
                        Button { pick(.custom(start: start, end: end)) } label: {
                            Text("Scan these dates").fontWeight(.semibold).foregroundStyle(Color.roomyLink)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .tint(Color.roomyLink)
            .scrollContentBackground(.hidden)
            .background(Color.roomyCanvas.ignoresSafeArea())
            .navigationTitle("Photos to scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ title: String, selected: Bool) -> some View {
        HStack {
            Text(title).foregroundStyle(Color.roomyInk)
            Spacer()
            if selected {
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.roomyLink)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func pick(_ range: ScanRange) {
        Haptics.tick()
        model.setScanRange(range)
        dismiss()
    }
}
