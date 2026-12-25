import SwiftUI

/// The Ghost Room: Room2D.tsx of the website, 400 by 260.
struct RoomPage: View {
    private struct Walls {
        let back: UInt32, wall: UInt32, floor: UInt32, trim: UInt32
    }

    private static let walls: [String: Walls] = [
        "stage-stripes": Walls(back: 0x170C16, wall: 0x7A4A6A, floor: 0x4A2C40, trim: 0xA86F90),
        "stage-grid": Walls(back: 0x0B1520, wall: 0x4A6A86, floor: 0x2C3F55, trim: 0x7AA0C0),
        "stage-stars": Walls(back: 0x070A22, wall: 0x2F3A7A, floor: 0x222A55, trim: 0x6A78C8),
        "stage-dusk": Walls(back: 0x1A0C0A, wall: 0x7A4A3A, floor: 0x45281F, trim: 0xC08060),
    ]
    private static let plain = Walls(back: 0x0E0D1F, wall: 0x5B4A86, floor: 0x3A2F55, trim: 0x7A68A8)
    private static let spots: [(x: Double, y: Double)] = [(0.16, 0.52), (0.38, 0.60), (0.62, 0.54), (0.86, 0.62)]

    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let t = model.t
        let items = model.standing.owned.filter { id in Item.all.contains { $0.id == id && $0.kind == .room } }
        let walls = model.standing.worn(.stage).flatMap { Self.walls[$0] } ?? Self.plain
        ScrollView {
            VStack(spacing: 14) {
                Canvas { context, size in
                    context.scaleBy(x: size.width / 400, y: size.width / 400)
                    Self.draw(&context, walls, Set(items))
                }
                .overlay { GeometryReader { ghosts($0.size) } }
                .aspectRatio(400 / 260, contentMode: .fit).clipShape(.rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.ink, lineWidth: 3) }
                if items.isEmpty { Text(verbatim: t("roomEmpty")).font(.subheadline).foregroundStyle(Color.muted) }
            }
            .padding(16).frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        }
        .page(t("roomTitle"))
        .toolbar {
            if !items.isEmpty { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: URL(string: "\(Content.site)/room/#r=\(items.joined(separator: ","))")!) { Icon("share") }.accessibilityLabel(t("roomShare")) } }
        }
    }

    private func ghosts(_ size: CGSize) -> some View {
        TimelineView(.animation(paused: still)) { time in
            ForEach(Array(zip(Self.spots, model.content.ghosts).enumerated()), id: \.offset) { i, pair in
                let angle = still ? 0 : (time.date.timeIntervalSinceReferenceDate / 3.2 + Double(i) * 0.19) * 2 * .pi
                Art("stage-\(pair.1.id)").frame(width: size.width * 0.15).rotationEffect(.degrees(0.6 * sin(angle))).offset(x: size.width * (pair.0.x - 0.075), y: size.height * pair.0.y - 4 * (1 - cos(angle)))
                    .accessibilityLabel(pair.1.name)
            }
        }
    }

    private static func draw(_ context: inout GraphicsContext, _ walls: Walls, _ items: Set<String>) {
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ hex: UInt32, _ round: Double = 0) { context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: round), with: .color(Color(hex: hex))) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ hex: UInt32, line: Double = 0, opacity: Double = 1) {
            let path = Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
            if line > 0 { context.stroke(path, with: .color(Color(hex: hex)), lineWidth: line) } else { context.fill(path, with: .color(Color(hex: hex).opacity(opacity))) }
        }
        func shape(_ hex: UInt32, opacity: Double = 1, _ build: (inout Path) -> Void) { context.fill(Path(build), with: .color(Color(hex: hex).opacity(opacity))) }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

        box(0, 0, 400, 260, walls.back)
        box(10, 10, 380, 188, walls.wall)
        shape(walls.floor) { $0.addLines([p(10, 198), p(390, 198), p(400, 250), p(0, 250)]) }
        box(10, 194, 380, 6, walls.trim)
        if items.contains("furn-window") {
            box(58, 43, 84, 84, 0x6A5A90, 3)
            box(64, 49, 72, 72, 0x0B1238)
            oval(114, 72, 9, 9, 0xF4F0C8)
            oval(118, 69, 8, 8, 0x0B1238)
            for (x, y) in [(78.0, 62.0), (96, 100), (124, 104), (82, 88)] { oval(x, y, 1.4, 1.4, 0xFFFFFF) }
            box(98.5, 49, 3, 72, 0x6A5A90)
            box(64, 83.5, 72, 3, 0x6A5A90)
        }
        if items.contains("furn-poster") {
            box(236, 46, 66, 86, 0x7A6A50)
            box(239, 49, 60, 80, 0xE8DCC0)
            box(244, 54, 50, 70, 0x2A2658)
            oval(269, 80, 11, 11, 0xF4F0C8)
            shape(0xFFFFFF, opacity: 0.9) {
                $0.move(to: p(257, 124))
                $0.addLine(to: p(257, 106))
                $0.addQuadCurve(to: p(281, 106), control: p(269, 88))
                for point in [p(281, 124), p(277, 120), p(273, 124), p(269, 120), p(265, 124), p(261, 120)] { $0.addLine(to: point) }
            }
        }
        if items.contains("furn-rug") {
            oval(140, 228, 112, 20, 0xA0405A)
            oval(140, 228, 84, 14, 0xE8B0A0, line: 3)
            oval(140, 228, 52, 8, 0x7A2C44)
        }
        if items.contains("furn-lamp") {
            oval(205, 150, 46, 46, 0xFFC27A, opacity: 0.16)
            box(203, 150, 4, 78, 0x4A3A2A)
            oval(205, 229, 14, 4, 0x4A3A2A)
            shape(0xFFD89A) { $0.addLines([p(190, 152), p(196, 128), p(214, 128), p(220, 152)]) }
        }
        if items.contains("furn-plant") {
            shape(0x4A9A5A) {
                $0.move(to: p(24, 190))
                $0.addQuadCurve(to: p(24, 142), control: p(6, 160))
                $0.addQuadCurve(to: p(34, 180), control: p(28, 172))
                $0.closeSubpath()
                $0.move(to: p(30, 190))
                $0.addQuadCurve(to: p(54, 148), control: p(34, 156))
                $0.addQuadCurve(to: p(38, 190), control: p(48, 178))
                $0.closeSubpath()
                $0.move(to: p(28, 190))
                $0.addQuadCurve(to: p(34, 134), control: p(26, 150))
                $0.addQuadCurve(to: p(34, 190), control: p(44, 158))
                $0.closeSubpath()
            }
            shape(0xB86A4A) { $0.addLines([p(14, 190), p(42, 190), p(38, 226), p(18, 226)]) }
        }
        if items.contains("furn-bed") {
            box(262, 176, 124, 46, 0x7A5A3A, 4)
            box(266, 164, 120, 30, 0xD8D0F0, 6)
            box(266, 176, 86, 22, 0x7A68C8, 4)
            box(270, 166, 30, 14, 0xFFFFFF, 6)
            box(262, 222, 6, 10, 0x4A3A2A)
            box(380, 222, 6, 10, 0x4A3A2A)
        }
    }
}
