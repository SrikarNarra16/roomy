import SwiftUI
import RoomyCore

// MARK: - Buttons

enum RoomyButtonKind { case accent, destructive }

/// The main action on a screen: full width, capsule, ink fill with paper-coloured text (or red for the final delete).
/// `.accent` is the ink button; the name stays so older call sites read the same.
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var kind: RoomyButtonKind = .accent
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s) {
                if let systemImage { Image(systemName: systemImage).font(.body.weight(.medium)) }
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.roomyHeadline)
            .foregroundStyle(isEnabled ? foreground : Color.roomyTertiary)
            .frame(maxWidth: .infinity, minHeight: Spacing.buttonHeight)
            .padding(.horizontal, Spacing.m)
            .background(isEnabled ? fill : Color.roomySurface2, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }

    private var fill: Color { kind == .destructive ? .roomyDanger : .roomyButton }
    private var foreground: Color { kind == .destructive ? .white : .roomyOnButton }
}

/// A quieter full-width action: ink text on a hairline outline.
struct SecondaryButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s) {
                if let systemImage { Image(systemName: systemImage).font(.body.weight(.medium)) }
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.roomyHeadline)
            .foregroundStyle(isEnabled ? Color.roomyInk : Color.roomyTertiary)
            .frame(maxWidth: .infinity, minHeight: Spacing.buttonHeight)
            .padding(.horizontal, Spacing.m)
            .background(Color.roomySurface, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.roomyLine, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/// A compact capsule button for bars and cards.
struct PillButton: View {
    let title: String
    var systemImage: String?
    var kind: Kind = .accent
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    enum Kind { case accent, destructive, neutral }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).font(.subheadline.weight(.medium)) }
                Text(title).lineLimit(1)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isEnabled ? foreground : Color.roomyTertiary)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 44)
            .background(isEnabled ? fill : Color.roomySurface2, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }

    private var fill: Color {
        switch kind {
        case .accent: .roomyButton
        case .destructive: .roomyDanger
        case .neutral: .roomySurface2
        }
    }

    private var foreground: Color {
        switch kind {
        case .accent: .roomyOnButton
        case .destructive: .white
        case .neutral: .roomyInk
        }
    }
}

/// A round icon button, like the close and settings buttons.
struct CircleIconButton: View {
    let systemImage: String
    let label: String
    var size: CGFloat = 36
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(Color.roomyInk)
                .frame(width: size, height: size)
                .background(Color.roomySurface2, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Sinks a little while pressed.
struct PressableStyle: ButtonStyle {
    /// Big surfaces sink less than small buttons, so the press reads the same size to the eye.
    var scale: CGFloat = 0.98
    var haptic = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(configuration.isPressed ? .roomySnappy : .roomySpring, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && haptic { Haptics.press() }
            }
            // iPad pointer and trackpad: a soft highlight under the pointer, like system buttons.
            .hoverEffect(.highlight)
    }
}

// MARK: - Surfaces

/// A surface for a group of rows or a block of content: white (or near black) with a hairline edge, no shadow.
struct Card<Content: View>: View {
    var padding: CGFloat = Spacing.m
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
                .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
    }
}

/// The one icon style in Roomy: a plain SF Symbol in the secondary ink, with no tile behind it.
/// Small sizes sit in rows; large sizes (48 and up) are the quiet picture at the top of an empty state.
struct IconTile: View {
    let systemImage: String
    var size: CGFloat = 24
    var muted = false
    /// The mint, for the rare icon that means "room" or "Pro".
    var accent = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: glyph, weight: size >= 48 ? .light : .regular))
            .foregroundStyle(accent ? Color.roomyLink : (muted ? Color.roomyTertiary : Color.roomyMuted))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private var glyph: CGFloat { size >= 48 ? size * 0.62 : min(size * 0.74, 19) }
}

/// A quiet label above a group: small, medium weight, secondary ink, with an optional action on the right.
struct SectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.roomyLabel)
                .foregroundStyle(Color.roomyMuted)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Spacing.s)
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(actionTitle).lineLimit(1).minimumScaleFactor(0.75)
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    .font(.roomyLabel)
                    .foregroundStyle(Color.roomyInk)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.top, Spacing.s)
    }
}

/// A tappable row inside a card: a plain icon, title, subtitle and a chevron.
struct RowLink: View {
    let systemImage: String
    let title: String
    var subtitle: String?
    var trailing: String?
    let action: () -> Void

    /// Width of the icon column, shared with `RowDivider` so the hairline lines up with the text.
    static let iconWidth: CGFloat = 24
    static let gap: CGFloat = 14

    var body: some View {
        Button(action: action) {
            HStack(spacing: Self.gap) {
                IconTile(systemImage: systemImage, size: Self.iconWidth)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body).foregroundStyle(Color.roomyInk)
                    if let subtitle {
                        Text(subtitle).font(.footnote).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: Spacing.s)
                if let trailing {
                    Text(trailing).font(.subheadline).foregroundStyle(Color.roomyMuted)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.roomyTertiary)
            }
            .padding(.vertical, 13)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 1))
    }
}

/// A hairline between rows, inset to line up with the row text.
struct RowDivider: View {
    var inset: CGFloat = Spacing.m + RowLink.iconWidth + RowLink.gap
    var body: some View {
        Rectangle().fill(Color.roomyLine).frame(height: Spacing.hairline).padding(.leading, inset)
    }
}

/// A small tick and words, for empty piles and finished steps.
struct AllClearLabel: View {
    var text = "All clear"
    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Color.roomyMint)
            Text(text).foregroundStyle(Color.roomyMuted)
        }
        .font(.footnote)
    }
}

// MARK: - Storage ring

/// How much room the device has. Free space is mint and grows clockwise from the top; right after it, the
/// space Roomy can free is pale mint, so clearing it turns pale into full mint. The rest, used, is a quiet
/// neutral track.
struct StorageRing: View {
    /// 0...1 of device storage that's free.
    var free: Double
    /// 0...1 of device storage Roomy can free.
    var reclaimable: Double
    var lineWidth: CGFloat = 7

    var body: some View {
        let free = min(max(free, 0), 1)
        let canFree = min(max(reclaimable, 0), 1 - free)
        ZStack {
            Circle().stroke(Color.roomyRingUsed, lineWidth: lineWidth)
            if canFree > 0.002 {
                Circle()
                    .trim(from: free, to: free + canFree)
                    .stroke(Color.roomyMintPale, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if free > 0.002 {
                Circle()
                    .trim(from: 0, to: free)
                    .stroke(Color.roomyMint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .animation(.roomySpring, value: free)
        .animation(.roomySpring, value: canFree)
        .accessibilityElement()
        .accessibilityLabel("Storage, \(Int((free * 100).rounded())) percent free")
    }
}

/// Roomy's mark: the storage ring from the home screen, with the slice Roomy frees lifted out of it.
/// The ring is ink and the slice is mint.
/// Pass one `color` to draw it in a single colour, as on the Wrapped cards.
/// Geometry (in a unit square): stroke 0.17, slice lifted 0.06 outward, slice from -72° to -12°,
/// ring from 14° to 262°. docs/brand/roomy-mark.svg has the same shape for the website.
struct RoomyMark: View {
    private let color: Color
    private let accent: Color
    private let lifted: Bool

    /// Ink ring with a mint slice.
    init(lifted: Bool = true) {
        color = .roomyInk; accent = .roomyMint; self.lifted = lifted
    }

    /// One colour, or a ring and slice colour of your own.
    init(color: Color, accent: Color? = nil, lifted: Bool = true) {
        self.color = color; self.accent = accent ?? color; self.lifted = lifted
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let style = StrokeStyle(lineWidth: side * RoomyMarkArc.stroke, lineCap: .round, lineJoin: .round)
            ZStack {
                RoomyMarkArc(start: 14, end: 262, lift: 0).stroke(color, style: style)
                RoomyMarkArc(start: -72, end: -12, lift: lifted ? RoomyMarkArc.liftAmount : 0).stroke(accent, style: style)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// One piece of the mark: an arc of the ring, moved outward along its middle by `lift`.
struct RoomyMarkArc: Shape {
    static let stroke: CGFloat = 0.17
    static let liftAmount: Double = 0.06

    var start: Double
    var end: Double
    var lift: Double

    var animatableData: Double {
        get { lift }
        set { lift = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let radius = side / 2 - side * Self.stroke / 2 - side * Self.liftAmount
        let middle = (start + end) / 2 * .pi / 180
        let center = CGPoint(x: rect.midX + cos(middle) * lift * side,
                             y: rect.midY + sin(middle) * lift * side)
        var path = Path()
        let steps = 48
        for step in 0...steps {
            let angle = (start + (end - start) * Double(step) / Double(steps)) * .pi / 180
            let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}

/// The wordmark: the mark and "Roomy" set in New York. The slice lifts out once when it first appears.
struct RoomyWordmark: View {
    var markSize: CGFloat = 22
    var font: Font = .roomyWordmark
    @State private var lifted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Spacing.s) {
            RoomyMark(lifted: lifted || reduceMotion).frame(width: markSize, height: markSize)
            Text("Roomy").font(font).foregroundStyle(Color.roomyInk)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Roomy")
        .accessibilityAddTraits(.isHeader)
        .onAppear {
            guard !lifted else { return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.35)) { lifted = true }
        }
    }
}

/// A rolling number for sizes (uses the shared Format so iPhone and Android read the same).
struct SizeText: View {
    let bytes: Int64
    var font: Font = .roomyNumber
    /// Tighter letter spacing for very large sizes, where the default spacing looks loose.
    var tracking: CGFloat = 0
    var body: some View {
        Text(Format.bytes(bytes))
            .font(font)
            .tracking(tracking)
            .contentTransition(.numericText(value: Double(bytes)))
            .animation(.roomySpring, value: bytes)
    }
}


/// The close button for sheets. On iOS 26 it uses the system's own round glass close button,
/// so it doesn't sit inside a second circle. Earlier versions get Roomy's round icon button.
struct SheetCloseButton: View {
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close, action: action) {
                Image(systemName: "xmark")
            }
            .accessibilityLabel("Close")
            .keyboardShortcut(.cancelAction)
        } else {
            CircleIconButton(systemImage: "xmark", label: "Close", size: 30, action: action)
                .keyboardShortcut(.cancelAction)
        }
    }
}
