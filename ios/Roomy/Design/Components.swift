import SwiftUI
import RoomyCore

/// The primary action: mint fill, ink label, full width, with a light haptic.
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var tint: Color = .roomyMint
    var foreground: Color = .roomyOnMint
    let action: () -> Void
    @State private var taps = 0
    @AppStorage("haptics") private var hapticsOn = true

    var body: some View {
        Button { taps += 1; action() } label: {
            Label { Text(title) } icon: { if let systemImage { Image(systemName: systemImage) } }
                .font(.roomyHeadline)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(foreground)
                .background(tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: taps) { _, _ in hapticsOn }
    }
}

struct SecondaryButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(title, action: action)
            .font(.roomyHeadline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Color.roomyInk)
            .background(Color.roomySurface2, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .buttonStyle(PressableStyle())
    }
}

/// Scales down slightly while pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.roomySpring, value: configuration.isPressed)
    }
}

/// A rounded card on the surface colour.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).stroke(Color.roomyLine, lineWidth: 0.5))
    }
}

/// The storage ring: how full the phone is, with the part Roomy can free shown in mint.
struct StorageRing: View {
    /// 0...1 of device storage used.
    var used: Double
    /// 0...1 of device storage Roomy can free (drawn at the end of the used arc).
    var reclaimable: Double
    var lineWidth: CGFloat = 18

    var body: some View {
        ZStack {
            Circle().stroke(Color.roomySurface2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(used - reclaimable, 0))
                .stroke(Color.roomyInk.opacity(0.85), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: max(used - reclaimable, 0), to: used)
                .stroke(Color.roomyMint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.roomySpring, value: used)
        .animation(.roomySpring, value: reclaimable)
        .accessibilityElement()
        .accessibilityLabel("Storage \(Int(used * 100)) percent used, \(Int(reclaimable * 100)) percent can be freed")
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

