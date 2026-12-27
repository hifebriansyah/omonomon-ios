import SwiftUI

/// The comic stage behind a ghost: dots in her colour, darker when it is late in Jakarta.
struct StageLook: View {
    let ghost: Ghost

    var body: some View {
        Canvas { context, size in
            context.fill(all(size), with: .color(Color(mix: ghost.hex, 0.28, 0xFFFFFF)))
            context.fill(.dots(size, 14, 1.8), with: .color(ghost.color.opacity(0.55)))
            switch DayPart(at: now()) { // it is late in Jakarta
            case .night: context.fill(all(size), with: .color(Color(hex: 0x0C0C30).opacity(0.3)))
            case .evening: context.fill(all(size), with: .color(Color(hex: 0x461E46).opacity(0.1)))
            default: break
            }
        }
        .accessibilityHidden(true)
    }

    private func all(_ size: CGSize) -> Path { Path(CGRect(origin: .zero, size: size)) }
}

extension Path {
    /// Dots `step` apart.
    static func dots(_ size: CGSize, _ step: Double, _ radius: Double, from first: CGPoint? = nil) -> Path {
        Path { path in
            for y in stride(from: first?.y ?? step / 2, to: size.height + radius, by: step) {
                for x in stride(from: first?.x ?? step / 2, to: size.width + radius, by: step) { path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)) }
            }
        }
    }

    /// Slanted bands: `band` of every `step` is filled, along the top.
    static func bands(_ size: CGSize, _ band: Double, _ step: Double, down: Bool) -> Path {
        Path { path in
            let h = size.height
            for x in stride(from: down ? -h : 0, to: down ? size.width : size.width + h, by: step) {
                let end = down ? x + h : x - h
                path.addLines([CGPoint(x: x, y: 0), CGPoint(x: x + band, y: 0), CGPoint(x: end + band, y: h), CGPoint(x: end, y: h)])
                path.closeSubpath()
            }
        }
    }
}
