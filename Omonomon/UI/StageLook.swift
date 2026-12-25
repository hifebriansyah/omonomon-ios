import SwiftUI

/// The comic stage behind a ghost: the looks of app/styles/app.css of the website.
struct StageLook: View {
    let ghost: Ghost
    /// What is worn from the shop.
    let look: String?
    /// She has her own look, a present of the bond.
    let isOwn: Bool

    var body: some View {
        Canvas { context, size in
            paint(&context, size)
            switch DayPart(at: now()) { // it is late in Jakarta
            case .night: context.fill(all(size), with: .color(Color(hex: 0x0C0C30).opacity(0.3)))
            case .evening: context.fill(all(size), with: .color(Color(hex: 0x461E46).opacity(0.1)))
            default: break
            }
        }
        .accessibilityHidden(true)
    }

    private func all(_ size: CGSize) -> Path { Path(CGRect(origin: .zero, size: size)) }

    private func paint(_ context: inout GraphicsContext, _ size: CGSize) {
        let accent = ghost.color
        func base(_ part: Double) { context.fill(all(size), with: .color(Color(mix: ghost.hex, part, 0xFFFFFF))) }
        func moon(_ hex: UInt32, _ x: Double, _ y: Double, _ radius: Double) { context.fill(Path(ellipseIn: CGRect(x: size.width * x - radius, y: size.height * y - radius, width: radius * 2, height: radius * 2)), with: .color(Color(hex: hex))) }
        func rows(_ step: Double, _ height: Double, _ color: Color) {
            context.fill(Path { path in for y in stride(from: 0, to: size.height, by: step) { path.addRect(CGRect(x: 0, y: y, width: size.width, height: height)) } }, with: .color(color))
        }
        switch look {
        case "stage-stripes":
            base(0.28)
            context.fill(.bands(size, 14, 31, down: false), with: .color(accent.opacity(0.35)))
        case "stage-grid":
            context.fill(all(size), with: .color(Color(hex: 0xFFFDF4)))
            rows(20, 1, accent.opacity(0.4))
            context.fill(Path { path in for x in stride(from: 0, to: size.width, by: 20) { path.addRect(CGRect(x: x, y: 0, width: 1, height: size.height)) } }, with: .color(accent.opacity(0.4)))
        case "stage-stars":
            context.fill(all(size), with: .color(Color(hex: 0x1B1F3A)))
            context.fill(.dots(size, 37, 1.2), with: .color(.white))
            context.fill(.dots(size, 61, 1.5, from: CGPoint(x: 48, y: 52)), with: .color(Color(hex: 0xFFE9A8)))
        case "stage-dusk":
            context.fill(all(size), with: .linearGradient(Gradient(colors: [Color(hex: 0x3A2A4D), Color(mix: ghost.hex, 0.45, 0xF4A36B)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            moon(0xFFF3C4, 0.78, 0.2, 19)
        default:
            base(isOwn && ghost.id == "1" ? 0.35 : 0.28)
            context.fill(.dots(size, 14, 1.8), with: .color(accent.opacity(isOwn && ["2", "3"].contains(ghost.id) ? 0.45 : 0.55)))
            guard isOwn else { return }
            switch ghost.id {
            case "1": moon(0xFFF8D8, 0.8, 0.18, 23)
            case "2": rows(28, 2, accent.opacity(0.35))
            case "3":
                let leaves = Path { path in
                    for (first, step) in [(CGPoint(x: 18, y: 27), 90.0), (CGPoint(x: 84, y: 72), 120.0)] {
                        for y in stride(from: first.y, to: size.height, by: step) {
                            for x in stride(from: first.x, to: size.width, by: step) { path.addEllipse(in: CGRect(x: x - 7, y: y - 4, width: 14, height: 8)) }
                        }
                    }
                }
                context.fill(leaves, with: .color(Color(mix: ghost.hex, 0.7, 0xFFFFFF)))
            case "4":
                let hill = Path { $0.addLines([CGPoint(x: size.width, y: size.height * 0.45), CGPoint(x: size.width, y: size.height), CGPoint(x: 0, y: size.height), CGPoint(x: 0, y: size.height * 0.78)]) }
                context.fill(hill, with: .color(accent.opacity(0.4)))
            default: break
            }
        }
    }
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
