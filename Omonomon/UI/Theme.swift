import SwiftUI

// The colours of the website (app/styles/app.css), which has one theme only: dark.
extension Color {
    static let back = Color(hex: 0x1B1D23)
    static let ink = Color(hex: 0x14151A)
    static let words = Color(hex: 0xE4E7ED)
    static let muted = Color(hex: 0x8A92A1)
    static let soft = Color(hex: 0xCFD4DE)
    static let preview = Color(hex: 0xB6BCC9)
    static let panel = Color(hex: 0x262932)
    static let row = Color(hex: 0x20232B)
    static let line = Color(hex: 0x2A2D36)
    static let edge = Color(hex: 0x3A3E4A)
    static let menu = Color(hex: 0x2B2F39)
    static let paper = Color(hex: 0xEEF1F8)
    static let candle = Color(hex: 0xFFB454)
    static let good = Color(hex: 0x7BD88F)
    static let bad = Color(hex: 0xFF6B81)
    static let link = Color(hex: 0xC9B3EE)
    static let brand = Color(hex: 0xA47FD0)

    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    /// `part` of `a`, the rest `b`: color-mix(in srgb, a part, b).
    init(mix a: UInt32, _ part: Double, _ b: UInt32) {
        func channel(_ shift: UInt32) -> Double { (Double(a >> shift & 255) * part + Double(b >> shift & 255) * (1 - part)) / 255 }
        self.init(.sRGB, red: channel(16), green: channel(8), blue: channel(0))
    }
}

extension Ghost {
    var hex: UInt32 { UInt32(accent.dropFirst(), radix: 16) ?? 0xA47FD0 }
    var color: Color { Color(hex: hex) }
}

extension Font {
    static let comicName = "ComicNeue-Bold"

    /// The comic letters, which grow with the size the visitor chose for text.
    static func comic(_ size: CGFloat) -> Font { .custom(comicName, size: size) }
}

/// Every page is this wide at most.
let pageWidth: CGFloat = 520

/// A Lucide icon (tools/make_icons.py).
struct Icon: View {
    let name: String
    let size: CGFloat

    init(_ name: String, size: CGFloat = 21) {
        self.name = name
        self.size = size
    }

    var body: some View { Image(name).resizable().frame(width: size, height: size).accessibilityHidden(true) }
}

/// The small title over a part of a page.
struct Heading: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(verbatim: text.uppercased()).font(.footnote.weight(.bold)).kerning(0.8).foregroundStyle(Color.muted)
            .padding(.top, 20).padding(.bottom, 2).accessibilityAddTraits(.isHeader)
    }
}

/// The look of a button with a thin line around it.
struct Outlined: View {
    let text: String
    var isFaint = false

    var body: some View {
        Text(verbatim: text).font(.footnote).lineLimit(1).foregroundStyle(Color.words).padding(.horizontal, 14).frame(minHeight: 36)
            .overlay { Capsule().strokeBorder(Color.muted) }.opacity(isFaint ? 0.55 : 1).contentShape(.capsule)
    }
}

/// A progress bar with `part` of it done.
struct Bar: View {
    let part: Double
    let color: Color
    var height: CGFloat = 8

    var body: some View {
        Capsule().fill(Color.edge).overlay { GeometryReader { Rectangle().fill(color).frame(width: $0.size.width * part) } }.clipShape(.capsule).frame(height: height).accessibilityHidden(true)
    }
}

// MARK: - Pictures

/// A picture of the app itself: face-, head- or stage- and the ghost's number (Data/).
struct Art: View {
    @MainActor private static var known: [String: UIImage] = [:]
    let name: String

    init(_ name: String) { self.name = name }

    private var picture: UIImage {
        if let picture = Self.known[name] { return picture }
        let picture = Bundle.main.url(forResource: name, withExtension: "webp").flatMap { UIImage(contentsOfFile: $0.path) } ?? UIImage()
        Self.known[name] = picture
        return picture
    }

    var body: some View { Image(uiImage: picture).resizable().scaledToFit() }
}

/// Her face in a circle. `line` is the ring around it.
struct Face: View {
    let ghost: Ghost
    let size: CGFloat
    var line: CGFloat = 0
    var isHead = false
    var frame: String?

    var body: some View {
        Art("\(isHead ? "head" : "face")-\(ghost.id)").frame(width: size, height: size).background(Color.paper).clipShape(.circle)
            .overlay { if line > 0 { Circle().strokeBorder(ghost.color, lineWidth: line) } }
            .background { FrameLook(id: frame) }
            .accessibilityHidden(true)
    }
}

/// A profile frame from the shop: rings around the picture, with a glow.
private struct FrameLook: View {
    private static let rings: [String: [UInt32]] = [
        "frame-gold": [0xF5C542], "frame-ember": [0xFF7A45], "frame-moon": [0xCFE3FF], "frame-rainbow": [0xFF6B9D, 0xFFD166, 0x6BD6FF],
        "frame-ribbon-1": [0xA47FD0], "frame-ribbon-2": [0x4EC9B0], "frame-ribbon-3": [0xF28FB5], "frame-ribbon-4": [0x8FD16B],
    ]
    let id: String?

    var body: some View {
        if let id, let rings = Self.rings[id] {
            ZStack {
                ForEach(Array(rings.enumerated().reversed()), id: \.offset) { i, hex in
                    Circle().fill(Color(hex: hex)).padding(-3 * CGFloat(i + 1)).shadow(color: Color(hex: hex).opacity(rings.count == 1 ? 0.7 : 0), radius: 7)
                }
            }
        }
    }
}

/// A picture from the web, which can be missing.
@MainActor
@Observable
final class WebPicture {
    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 60 * 1024 * 1024
        return cache
    }()

    private(set) var image: UIImage?
    private(set) var failed = false

    init(_ url: URL?) {
        image = url.flatMap { Self.cache.object(forKey: $0 as NSURL) }
        failed = url == nil
    }

    func load(_ url: URL?) async {
        guard let url, image == nil else { return }
        do {
            let (data, _) = try await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad))
            guard let picture = await UIImage(data: data)?.byPreparingForDisplay() else { throw URLError(.cannotDecodeContentData) }
            Self.cache.setObject(picture, forKey: url as NSURL, cost: Int(picture.size.width * picture.size.height * 4))
            image = picture
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
