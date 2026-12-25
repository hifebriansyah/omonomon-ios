import SwiftUI

struct FeedPage: View {
    let model: AppModel
    let again: Int

    var body: some View {
        let t = model.t
        let feed = model.feed
        ScrollViewReader { list in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(feed.items) { WhisperCard(model: model, whisper: $0) }
                    HStack(spacing: 10) {
                        let key = feed.failed ? "whisperError" : feed.isLoading || !feed.isLoaded ? "loadingWord" : feed.items.isEmpty ? "whisperNone" : feed.more ? nil : "feedEnd"
                        if let key { Text(verbatim: t(key)).font(.footnote).foregroundStyle(Color.muted) }
                        if feed.failed { Button { Task { await model.loadMore() } } label: { Outlined(text: t("retryWord")) }.buttonStyle(.plain) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 60)
                    // comes near the screen: the next page loads
                    .task(id: feed.items.count) { if feed.isLoaded, feed.more, !feed.failed { await model.loadMore() } }
                }
                .padding(.horizontal, 16).frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
            }
            .safeAreaPadding(.bottom, 16) // the keyboard stays clear of the comment box
            .scrollDismissesKeyboard(.interactively)
            .refreshable {
                await model.checkNew(fresh: true)
                if !model.feed.waiting.isEmpty { model.showWaiting() }
            }
            .overlay(alignment: .top) {
                if !feed.waiting.isEmpty {
                    Button {
                        model.showWaiting()
                        top(list)
                    } label: {
                        Text(verbatim: "↑ \(t.count("newWhispers", feed.waiting.count))").font(.footnote).foregroundStyle(Color.ink).padding(.horizontal, 18).frame(minHeight: 36).background(Color.brand, in: .capsule).shadow(color: .black.opacity(0.45), radius: 7, y: 4)
                    }
                    .buttonStyle(.plain).padding(.top, 10)
                }
            }
            // the Whispers tab again: what is new, and back to the top
            .onChange(of: again) {
                Task {
                    await model.checkNew(fresh: true)
                    if !model.feed.waiting.isEmpty { model.showWaiting() }
                    top(list)
                }
            }
        }
        .page(t("tabWhispers"))
        .onAppear { model.markSeen() }
        .onChange(of: feed.items.first?.n) { if model.place == .whispers { model.markSeen() } }
    }

    private func top(_ list: ScrollViewProxy) { withAnimation { list.scrollTo(model.feed.items.first?.n, anchor: .top) } }
}

/// A whisper on its own page, with its comments.
struct WhisperPage: View {
    let model: AppModel
    let n: Int

    var body: some View {
        ScrollView {
            Group {
                switch model.singles[n] {
                case .found(let whisper): WhisperCard(model: model, whisper: whisper, isSingle: true)
                case .gone: Text(verbatim: model.t("whisperGone")).foregroundStyle(Color.muted).padding(24)
                default: Text(verbatim: model.t("loadingWord")).foregroundStyle(Color.muted).padding(24)
                }
            }
            .padding(.horizontal, 16).frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        }
        .safeAreaPadding(.bottom, 16) // the keyboard stays clear of the comment box
        .scrollDismissesKeyboard(.interactively)
        .page(model.t("tabWhispers"))
        .task { await model.openWhisper(n) }
    }
}

struct LovedPage: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if model.loved.isEmpty { Text(verbatim: model.t("lovedNone")).foregroundStyle(Color.muted).multilineTextAlignment(.center).padding(24) }
                ForEach(model.loved) { WhisperCard(model: model, whisper: $0, isKept: true) }
            }
            .padding(.horizontal, 16).frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        }
        .page(model.t("lovedTitle"))
    }
}

struct WhisperCard: View {
    let model: AppModel
    let whisper: Whisper
    let isSingle: Bool
    /// From the loved list, whose counts are old.
    let isKept: Bool
    @State private var isOpen: Bool

    init(model: AppModel, whisper: Whisper, isSingle: Bool = false, isKept: Bool = false) {
        (self.model, self.whisper, self.isSingle, self.isKept) = (model, whisper, isSingle, isKept)
        _isOpen = State(initialValue: isSingle)
    }

    var body: some View {
        if let ghost = model.content.ghost(whisper.ghost) { card(ghost) }
    }

    private func card(_ ghost: Ghost) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: Route.profile(ghost)) {
                HStack(spacing: 12) {
                    Face(ghost: ghost, size: 46, line: 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: ghost.name).font(.headline).foregroundStyle(Color.words)
                        Text(verbatim: model.times.short(whisper.t)).font(.caption).foregroundStyle(Color.muted)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if isSingle { words(ghost) } else { NavigationLink(value: Route.whisper(whisper.n)) { words(ghost) }.buttonStyle(.plain) }
            if let link = whisper.link { LinkCard(link: link, ghost: ghost) }
            actions(ghost)
            if isOpen { Comments(model: model, whisper: whisper, ghost: ghost) }
        }
        .padding(.vertical, 14).frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
    }

    @ViewBuilder private func words(_ ghost: Ghost) -> some View {
        let text = whisper.text[model.lang]
        if whisper.link == nil {
            StickyNote(n: whisper.n, text: text, ghost: ghost)
        } else {
            Text(verbatim: text).font(.comic(16)).foregroundStyle(Color(hex: 0xE8EBF2)).lineSpacing(4).multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10).padding(.bottom, 6).contentShape(.rect)
        }
    }

    private func actions(_ ghost: Ghost) -> some View {
        let t = model.t
        let isLoved = model.isLoved(whisper)
        return HStack(spacing: 18) {
            Button { model.love(whisper) } label: {
                action(isLoved ? "heart-filled" : "heart", isKept ? nil : model.loves(whisper), isLoved ? .bad : .muted)
            }
            .accessibilityLabel(t(isLoved ? "unloveWord" : "loveWord"))
            if !isKept {
                Button { isOpen.toggle() } label: { action("message-circle", whisper.comments, .muted) }.accessibilityLabel(t("commentWord")).accessibilityValue("\(whisper.comments)")
            }
            ShareLink(item: shareAddress(whisper, ghost.slug, model.lang)) { action("share", nil, .muted) }.accessibilityLabel(t("shareWord"))
        }
        .buttonStyle(.plain)
    }

    private func action(_ icon: String, _ count: Int?, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            Icon(icon).foregroundStyle(tint)
            if let count { Text(verbatim: "\(count)").font(.footnote).foregroundStyle(Color.muted) }
        }
        .frame(minWidth: 30, minHeight: 44, alignment: .leading).contentShape(.rect)
    }
}

/// What the ghost found: its picture, title and where it is from.
private struct LinkCard: View {
    let link: Found
    let ghost: Ghost
    @State private var picture: WebPicture
    @Environment(\.openURL) private var openURL

    init(link: Found, ghost: Ghost) {
        self.link = link
        self.ghost = ghost
        _picture = State(initialValue: WebPicture(link.thumb.flatMap(URL.init(string:))))
    }

    var body: some View {
        Button { if let url = link.target { openURL(url) } } label: {
            VStack(alignment: .leading, spacing: 0) {
                if !picture.failed || link.isVideo {
                    // until the picture is there its place is kept, so that the page does not jump
                    Color.line.aspectRatio(picture.image.map { max($0.size.width / $0.size.height, 0.75) } ?? (picture.failed ? 4 / 3 : 1), contentMode: .fit)
                        .overlay { if let image = picture.image { Image(uiImage: image).resizable().scaledToFill().allowsHitTesting(false) } }
                        .clipped()
                        .overlay { if link.isVideo { Icon("play-filled", size: 24).foregroundStyle(Color.ink).offset(x: 1.5).frame(width: 56, height: 56).background(ghost.color, in: .circle) } }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: link.title ?? link.url).font(.subheadline.bold()).foregroundStyle(Color.words).lineLimit(2).multilineTextAlignment(.leading)
                    Text(verbatim: link.from).font(.caption).foregroundStyle(Color.muted).lineLimit(1)
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.row).clipShape(.rect(cornerRadius: 12)).overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0x2F333D)) }.contentShape(.rect)
        }
        .buttonStyle(.plain).padding(.top, 6).padding(.bottom, 4).accessibilityAddTraits(.isLink)
        .task { await picture.load(link.thumb.flatMap(URL.init(string:))) }
    }
}

// MARK: - A plain thought is a sticky note

private struct StickyNote: View {
    private static let papers: [String: UInt32] = ["pocomon": 0xA07FD6, "ngesomon": 0xE2707F, "sundemon": 0xD99A3A, "kuntimon": 0x4DB58A]
    let n: Int
    let text: String
    let ghost: Ghost
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let paper = Self.papers[ghost.slug] ?? ghost.hex
        let tilt = n % 2 == 0 ? 0.6 : -0.7
        Color.clear.aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { box in
                    ZStack {
                        LinearGradient(colors: [Color(mix: paper, 0.9, 0xFFFFFF), Color(hex: paper)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        Canvas { context, size in Self.pattern(ghost.slug, &context, size) }
                        if ghost.slug == "sundemon", !still { Tears().rotationEffect(.degrees(-tilt)) }
                        Text(verbatim: text).font(.custom(Font.comicName, fixedSize: letters(box.size.width))).foregroundStyle(.white).multilineTextAlignment(.center).minimumScaleFactor(0.5)
                            .shadow(color: .black.opacity(0.3), radius: 2, y: 1).padding(box.size.width * 0.1)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 6)).shadow(color: .black.opacity(0.38), radius: 9, y: 8)
            .overlay(alignment: .top) { RoundedRectangle(cornerRadius: 2).fill(.white.opacity(0.38)).frame(width: 84, height: 20).rotationEffect(.degrees(-2)).offset(y: -9) } // a strip of tape
            .rotationEffect(.degrees(tilt)).padding(.top, 16).padding(.bottom, 10).contentShape(.rect)
            .accessibilityElement(children: .combine)
    }

    /// Short thoughts get bigger letters, like on the website.
    private func letters(_ side: CGFloat) -> CGFloat {
        if text.count <= 50 { return min(max(side * 0.08, 17.6), 38.4) }
        return text.count <= 100 ? min(max(side * 0.061, 16), 32) : min(max(side * 0.05, 15.2), 25.6)
    }

    /// Each ghost has her own faint pattern on the paper.
    private static func pattern(_ slug: String, _ context: inout GraphicsContext, _ size: CGSize) {
        let ink = GraphicsContext.Shading.color(.black.opacity(0.05))
        switch slug {
        case "pocomon": context.fill(.bands(size, 12.7, 36.8, down: true), with: ink) // the bands of a shroud
        case "ngesomon": // a heartbeat line
            let beat: [(Double, Double)] = [(0, 22), (17, 22), (21, 10), (27, 34), (32, 22), (56, 22)]
            let lines = Path { path in
                for y in stride(from: 0, to: size.height, by: 56) {
                    for x in stride(from: 0, to: size.width, by: 34) { path.addLines(beat.map { CGPoint(x: x + $0.0 * 0.607, y: y + 14.6 + $0.1 * 0.607) }) }
                }
            }
            context.stroke(lines, with: ink, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        case "sundemon": // window panes
            context.fill(Path { path in
                for y in stride(from: 0, to: size.height, by: 42) { path.addRect(CGRect(x: 0, y: y, width: size.width, height: 2)) }
                for x in stride(from: 0, to: size.width, by: 42) { path.addRect(CGRect(x: x, y: 0, width: 2, height: size.height)) }
            }, with: ink)
        case "kuntimon":
            context.fill(.dots(size, 64, 4.5, from: CGPoint(x: 16, y: 16)), with: ink)
            context.fill(.dots(size, 64, 4.5, from: CGPoint(x: 48, y: 48)), with: ink)
        default: break
        }
    }
}

/// Her note cries: three slow drops fall behind the words.
private struct Tears: View {
    var body: some View {
        TimelineView(.animation) { time in
            Canvas { context, size in
                let unit = size.width / 100
                for (x, period, start) in [(0.2, 9.0, 0.0), (0.58, 11, 0.32), (0.82, 8, 0.75)] {
                    let at = (time.date.timeIntervalSinceReferenceDate / period + start).truncatingRemainder(dividingBy: 1)
                    if at > 0.76 { continue }
                    let part = min(1, at / 0.68)
                    let y = (-4 + 108 * part * part) * unit
                    let shown = at < 0.06 ? at / 0.06 : at > 0.68 ? 1 - (at - 0.68) / 0.08 : 1
                    let left = x * size.width
                    let dark = Color(hex: 0x140C00)
                    context.fill(Path(CGRect(x: left - 0.3 * unit, y: y - 14 * unit, width: 0.6 * unit, height: 15 * unit)), with: .linearGradient(Gradient(colors: [dark.opacity(0), dark.opacity(0.3 * shown)]), startPoint: CGPoint(x: 0, y: y - 14 * unit), endPoint: CGPoint(x: 0, y: y + unit)))
                    context.fill(Path(ellipseIn: CGRect(x: left - 1.1 * unit, y: y, width: 2.2 * unit, height: 3.3 * unit)), with: .color(dark.opacity(0.4 * shown)))
                }
            }
        }
    }
}

// MARK: - Comments

private struct Comments: View {
    let model: AppModel
    let whisper: Whisper
    let ghost: Ghost
    @FocusState private var focused: Bool

    var body: some View {
        let t = model.t
        let n = whisper.n
        let state = model.remarks[n] ?? AppModel.Remarks()
        let hint = t("commentPlaceholder", ["name": ghost.name])
        VStack(alignment: .leading, spacing: 10) {
            Color.edge.frame(height: 1)
            if state.items?.isEmpty == true { Text(verbatim: t("commentNone")).font(.footnote).italic().foregroundStyle(Color.muted) }
            ForEach(state.items ?? []) { row($0) }
            if !state.status.isEmpty { Text(verbatim: t(state.status, ["name": ghost.name])).font(.footnote).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 8) {
                TextField("", text: Binding { model.remarks[n]?.draft ?? "" } set: { model.draft(n, $0) }, prompt: Text(verbatim: hint).foregroundStyle(Color.muted)).font(.subheadline).foregroundStyle(Color.words).tint(ghost.color)
                    .submitLabel(.send).focused($focused).onSubmit { model.comment(whisper) }.accessibilityLabel(hint)
                    .padding(.horizontal, 14).frame(minHeight: 40).background(Color.ink, in: .capsule).overlay { Capsule().strokeBorder(Color.edge) }
                Button {
                    focused = false // room for the answer
                    model.comment(whisper)
                } label: { Icon("send-horizontal", size: 19).foregroundStyle(Color.ink).offset(x: 1).frame(width: 40, height: 40).background(ghost.color, in: .circle) }
                    .buttonStyle(.plain).disabled(state.isSending).opacity(state.isSending ? 0.6 : 1).accessibilityLabel(t("commentSend"))
            }
            HStack(spacing: 0) {
                Text(verbatim: "\(t("commentAs")) \(model.nickname) · ")
                Button { model.go(.me) } label: { Text(verbatim: t("commentChange")).underline().frame(minHeight: 34).contentShape(.rect) }.buttonStyle(.plain)
            }
            .font(.caption).foregroundStyle(Color.muted)
        }
        .task { await model.loadComments(n) }
    }

    private func row(_ remark: Remark) -> some View {
        let t = model.t
        return HStack(alignment: .top, spacing: 8) {
            if remark.byGhost {
                Face(ghost: ghost, size: 26, line: 2)
            } else {
                Text(verbatim: remark.author.first.map { $0.uppercased() } ?? "?").font(.caption.bold()).foregroundStyle(Color.words).frame(width: 26, height: 26).background(Color.edge, in: .circle).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: remark.byGhost ? ghost.name : remark.author).font(.footnote.bold()).foregroundStyle(Color.words).lineLimit(1)
                    if remark.byGhost { Text(verbatim: t("commentGhost")).font(.caption2).foregroundStyle(Color.ink).padding(.horizontal, 6).background(ghost.color, in: .rect(cornerRadius: 8)) }
                    Spacer(minLength: 4)
                    Text(verbatim: model.times.short(remark.t)).font(.caption2).foregroundStyle(Color.muted).fixedSize()
                }
                Text(verbatim: remark.deleted ? t("commentDeleted") : remark.body[model.lang]).font(.subheadline).italic(remark.deleted).foregroundStyle(remark.deleted ? Color.muted : .words)
            }
            .accessibilityElement(children: .combine)
            if !remark.byGhost, !remark.deleted, model.mine.contains(remark.n) {
                Button { Task { await model.deleteComment(whisper, remark) } } label: { Icon("x", size: 15).foregroundStyle(Color.muted).frame(width: 32, height: 32).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(t("commentDelete"))
            }
        }
        .opacity(remark.n == Remark.pending ? 0.6 : 1)
    }
}
