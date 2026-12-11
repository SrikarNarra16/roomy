import SwiftUI
import RoomyCore

// MARK: - Buttons

enum RoomyButtonKind { case accent, destructive }

/// The main action on a screen: full width, capsule, accent fill with white text (or red for the final delete).
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var kind: RoomyButtonKind = .accent
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s) {
                if let systemImage { Image(systemName: systemImage).font(.body.weight(.semibold)) }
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

    private var fill: Color { kind == .destructive ? .roomyDanger : .roomyAccentFill }
    private var foreground: Color { kind == .destructive ? .white : .roomyOnAccent }
}

/// A quieter full-width action on the neutral fill.
struct SecondaryButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s) {
                if let systemImage { Image(systemName: systemImage).font(.body.weight(.semibold)) }
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.roomyHeadline)
            .foregroundStyle(isEnabled ? Color.roomyInk : Color.roomyTertiary)
            .frame(maxWidth: .infinity, minHeight: Spacing.buttonHeight)
            .padding(.horizontal, Spacing.m)
            .background(Color.roomySurface2, in: Capsule())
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
                if let systemImage { Image(systemName: systemImage).font(.subheadline.weight(.semibold)) }
                Text(title).lineLimit(1)
            }
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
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
        case .accent: .roomyAccentFill
        case .destructive: .roomyDanger
        case .neutral: .roomySurface2
        }
    }

    private var foreground: Color {
        switch kind {
        case .accent: .roomyOnAccent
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
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Color.roomyInk)
                .frame(width: size, height: size)
                .background(Color.roomySurface, in: Circle())
                .overlay(Circle().stroke(Color.roomyLine, lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Scales down slightly while pressed.
struct PressableStyle: ButtonStyle {
    /// Big surfaces like cards sink less than small buttons, so the press reads the same size to the eye.
    var scale: CGFloat = 0.97
    var haptic = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? -0.02 : 0)
            .animation(configuration.isPressed ? .roomySnappy : .roomySpring, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && haptic { Haptics.press() }
            }
    }
}

// MARK: - Surfaces

/// A flat rounded card on the surface colour. No borders or shadows: the canvas colour does the separating.
struct Card<Content: View>: View {
    var padding: CGFloat = Spacing.m
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
    }
}

/// The one icon style in Roomy: an SF Symbol in the accent colour on a soft accent square.
struct IconTile: View {
    let systemImage: String
    var size: CGFloat = 36
    var muted = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(muted ? Color.roomyMuted : Color.roomyLink)
            .frame(width: size, height: size)
            .background(muted ? Color.roomySurface2 : Color.roomyAccentSoft,
                        in: RoundedRectangle(cornerRadius: Spacing.cornerSmall, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A section title above a group of cards.
struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.roomyTitle3)
            .foregroundStyle(Color.roomyInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.s)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A tappable row inside a card: icon tile, title, subtitle and a chevron.
struct RowLink: View {
    let systemImage: String
    let title: String
    var subtitle: String?
    var trailing: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                IconTile(systemImage: systemImage)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    if let subtitle {
                        Text(subtitle).font(.subheadline).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: Spacing.s)
                if let trailing {
                    Text(trailing).font(.subheadline.weight(.semibold)).foregroundStyle(Color.roomyLink)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.roomyTertiary)
            }
            .padding(.vertical, Spacing.s + 4)
            .padding(.horizontal, Spacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// A hairline between rows, inset to line up with the row text.
struct RowDivider: View {
    var inset: CGFloat = Spacing.m + 36 + Spacing.m
    var body: some View {
        Rectangle().fill(Color.roomyLine).frame(height: 0.5).padding(.leading, inset)
    }
}

/// A small tick and words, for empty piles and finished steps.
struct AllClearLabel: View {
    var text = "All clear"
    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.roomyMint)
            Text(text).foregroundStyle(Color.roomyMuted)
        }
        .font(.subheadline)
    }
}

// MARK: - Storage ring

/// How full the phone is. The used part is the accent; the slice Roomy can free is a lighter accent at the end.
struct StorageRing: View {
    /// 0...1 of device storage used.
    var used: Double
    /// 0...1 of device storage Roomy can free.
    var reclaimable: Double
    var lineWidth: CGFloat = 12

    var body: some View {
        ZStack {
            Circle().stroke(Color.roomySurface2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(used - reclaimable, 0))
                .stroke(Color.roomyMint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if reclaimable > 0.002 {
                Circle()
                    .trim(from: max(used - reclaimable, 0), to: used)
                    .stroke(Color.roomyMint.opacity(0.35), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .animation(.roomySpring, value: used)
        .animation(.roomySpring, value: reclaimable)
        .accessibilityElement()
        .accessibilityLabel("Storage \(Int((used * 100).rounded())) percent used")
    }
}

/// Brand mark: a rounded square whose top-right corner opens into an arc, like a door swinging open.
struct RoomyMark: View {
    var color: Color = .roomyMint
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let lw = s * 0.12
            let r = s * 0.24
            let inset = lw / 2
            var p = Path()
            // From the top edge, run anticlockwise round the square and stop short of the top-right corner.
            p.move(to: CGPoint(x: s * 0.52, y: inset))
            p.addLine(to: CGPoint(x: inset + r, y: inset))
            p.addArc(center: CGPoint(x: inset + r, y: inset + r), radius: r, startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
            p.addLine(to: CGPoint(x: inset, y: s - inset - r))
            p.addArc(center: CGPoint(x: inset + r, y: s - inset - r), radius: r, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
            p.addLine(to: CGPoint(x: s - inset - r, y: s - inset))
            p.addArc(center: CGPoint(x: s - inset - r, y: s - inset - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
            p.addLine(to: CGPoint(x: s - inset, y: s * 0.52))
            ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            // The open door: a quarter arc swinging out from the top-right.
            var door = Path()
            door.addArc(center: CGPoint(x: s * 0.52, y: s * 0.52), radius: s * 0.30, startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
            ctx.stroke(door, with: .color(color.opacity(0.55)), style: StrokeStyle(lineWidth: lw * 0.7, lineCap: .round, dash: [lw * 0.01, lw * 1.1]))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// A rolling number for sizes (uses the shared Format so iPhone and Android read the same).
struct SizeText: View {
    let bytes: Int64
    var font: Font = .roomyNumber
    var body: some View {
        Text(Format.bytes(bytes))
            .font(font)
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
        } else {
            CircleIconButton(systemImage: "xmark", label: "Close", size: 30, action: action)
        }
    }
}
