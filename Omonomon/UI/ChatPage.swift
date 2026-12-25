import SwiftUI

struct ChatPage: View {
    let model: AppModel
    let ghost: Ghost
    @State private var isHistory: Bool

    init(model: AppModel, ghost: Ghost) {
        self.model = model
        self.ghost = ghost
        _isHistory = State(initialValue: model.historyOpen(ghost))
    }

    var body: some View {
        let t = model.t
        let messages = [model.greeting(ghost)] + model.chat(ghost)
        VStack(spacing: 12) {
            ZStack { if isHistory { History(times: model.times, ghost: ghost, messages: messages) } else { Stage(model: model, ghost: ghost, messages: messages) } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { StageLook(ghost: ghost, look: model.standing.worn(.stage), isOwn: model.standing.level(ghost.id) >= Levels.stage) }
                .clipShape(.rect(cornerRadius: 16)).padding(4).background(Color.ink, in: .rect(cornerRadius: 20))
                .background { RoundedRectangle(cornerRadius: 20).fill(.black.opacity(0.55)).offset(x: 6, y: 6) }
                .padding(.trailing, 6).padding(.bottom, 4)
            Composer(hint: t("sayTo", ["name": ghost.name]), send: t("sendWord"), accent: ghost.color) { model.send(ghost, $0) }
        }
        .padding(12)
        .frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        .page(ghost.name)
        .toolbar(.hidden, for: .tabBar)
        .toolbarRole(.editor) // only the arrow: there is no room for the word
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button { model.open(.profile(ghost)) } label: {
                    HStack(spacing: 10) {
                        let frame = model.standing.worn(.frame)
                        let isWide = frame == "frame-rainbow" // three rings, and the bar is 44 high
                        Face(ghost: ghost, size: isWide ? 26 : 34, line: 2, frame: frame).padding(.horizontal, isWide ? 9 : frame == nil ? 0 : 5)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: ghost.name).font(.headline).foregroundStyle(Color.words)
                            Text(verbatim: model.status(ghost)).font(.caption).foregroundStyle(Color.muted)
                        }
                        .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isHistory.toggle()
                    model.setHistoryOpen(ghost, isHistory)
                } label: { Icon(isHistory ? "x" : "history", size: 20).foregroundStyle(Color.ink).frame(width: 36, height: 36).background(ghost.color, in: .circle) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t(isHistory ? "historyClose" : "historyShow"))
            }
        }
    }
}

// MARK: - Her stage

private struct Stage: View {
    private static let bubbles: [String: UInt32] = ["bubble-mint": 0xDCF7E8, "bubble-rose": 0xFDE0E6, "bubble-sky": 0xDCECFF, "bubble-night": 0x25274D]
    private static let steps: [CGFloat] = [18.4, 16.8, 15.2, 13.6]

    let model: AppModel
    let ghost: Ghost
    let messages: [ChatMessage]
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var typed = Int.max
    @State private var hops = 0

    var body: some View {
        let last = messages.last { $0.who == .bot }!
        GeometryReader { box in
            // a phone on its side: a higher bubble, and what you said is beside her instead of under her
            let isLow = box.size.height < 240
            let bubbleMax = box.size.height * (isLow ? 0.48 : 0.23)
            let below: CGFloat = isLow ? 0 : 50
            let hero = max(box.size.height - 14 - bubbleMax - 26 - below, 40)
            let wide = (box.size.width - 28) * 0.94
            let worn = model.standing.worn(.bubble)
            let ink = worn == "bubble-night" ? Color(hex: 0xF1F1FF) : .ink
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Button { typed = .max } label: {
                    Group {
                        if model.isThinking(ghost) {
                            Dots(ink: ink)
                        } else {
                            let size = Self.size(last.text, wide - 42, bubbleMax - 34)
                            ViewThatFits(in: .vertical) {
                                words(last.text, size, ink)
                                ScrollView { words(last.text, size, ink) }
                            }
                            .frame(maxHeight: max(bubbleMax - 34, 24)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 21).padding(.vertical, 17)
                    .background { Bubble(back: worn.flatMap { Self.bubbles[$0] }.map { Color(hex: $0) } ?? .white, corner: 26, shadow: 5, tail: 0.5, half: 14, drop: 24) }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: wide)
                .accessibilityLabel(model.isThinking(ghost) ? "..." : last.text)
                Hero(ghost: ghost, still: still, hops: hops).frame(height: hero).frame(maxWidth: .infinity).padding(.bottom, below)
                    .overlay(alignment: .bottomTrailing) {
                        if let said = messages.last(where: { $0.who == .user }) {
                            Text(verbatim: said.text).font(.custom(Font.comicName, fixedSize: 14.7)).foregroundStyle(Color.ink).lineLimit(1)
                                .frame(minWidth: 62).padding(.horizontal, 17).padding(.vertical, 9)
                                .background { Bubble(back: ghost.color, corner: 20, shadow: 3, tail: 0.8, half: 8, drop: 12) }
                                .frame(maxWidth: box.size.width * (isLow ? 0.36 : 0.8), alignment: .trailing).frame(height: 45, alignment: .top).padding(.trailing, 6)
                        }
                    }
                    .padding(.top, 26)
            }
            .padding(.horizontal, 14).frame(width: box.size.width, height: box.size.height)
        }
        .task(id: last) { await type(last) }
    }

    /// An answer that just came is typed out, and so is the greeting of a chat that has not started.
    private func type(_ last: ChatMessage) async {
        let fresh = last.isGreeting ? messages.count == 1 && !model.greeted.contains(ghost.id) : last.t != nil && model.untyped[ghost.id] == last.t
        model.untyped[ghost.id] = nil
        model.greeted.insert(ghost.id)
        guard fresh, !still else { return typed = .max }
        AccessibilityNotification.Announcement(last.text).post()
        if !last.isGreeting { hops += 1 }
        typed = 0
        while typed < last.text.count {
            try? await Task.sleep(for: .milliseconds(22))
            if Task.isCancelled { return }
            if typed != .max { typed += 2 }
        }
    }

    private func words(_ text: String, _ size: CGFloat, _ ink: Color) -> some View {
        Text(verbatim: String(text.prefix(typed))).font(.custom(Font.comicName, fixedSize: size)).foregroundStyle(ink).multilineTextAlignment(.center).lineSpacing(size * 0.15)
    }

    /// The biggest letters with which the whole text fits; the longest texts scroll.
    private static func size(_ text: String, _ width: CGFloat, _ height: CGFloat) -> CGFloat {
        steps.first { size in
            let font = UIFont(name: Font.comicName, size: size) ?? .systemFont(ofSize: size)
            let style = NSMutableParagraphStyle()
            style.lineSpacing = size * 0.15
            let room = CGSize(width: width, height: .greatestFiniteMagnitude)
            return (text as NSString).boundingRect(with: room, options: .usesLineFragmentOrigin, attributes: [.font: font, .paragraphStyle: style], context: nil).height <= height
        } ?? steps.last!
    }
}

private struct Hero: View {
    let ghost: Ghost
    let still: Bool
    let hops: Int
    @State private var isShown = false

    var body: some View {
        TimelineView(.animation(paused: still)) { time in
            let angle = still ? 0 : time.date.timeIntervalSinceReferenceDate / 3.4 * 2 * .pi
            Art("stage-\(ghost.id)").offset(y: -4 * (1 - cos(angle))).rotationEffect(.degrees(0.6 * sin(angle)), anchor: .bottom)
        }
        .keyframeAnimator(initialValue: 0.0, trigger: still ? 0 : hops) { view, up in
            view.scaleEffect(x: 1 - 0.05 * up, y: 1 + 0.07 * up, anchor: .bottom).offset(y: -14 * up)
        } keyframes: { _ in
            CubicKeyframe(1, duration: 0.15)
            CubicKeyframe(-0.4, duration: 0.15)
            CubicKeyframe(0, duration: 0.2)
        }
        .opacity(isShown ? 1 : 0).blur(radius: isShown || still ? 0 : 10)
        .onAppear { withAnimation(.easeInOut(duration: still ? 0 : 1.4)) { isShown = true } }
        .accessibilityElement().accessibilityLabel(ghost.name).accessibilityAddTraits(.isImage)
    }
}

/// A comic bubble: a hard shadow, a black line, and a tail at `tail` of the width.
private struct Bubble: View {
    let back: Color
    let corner: CGFloat
    let shadow: CGFloat
    let tail: CGFloat
    let half: CGFloat
    let drop: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(Color.ink).offset(x: shadow, y: shadow)
            RoundedRectangle(cornerRadius: corner).fill(Color.ink)
            Tail(at: tail, half: half, drop: drop, up: 3).fill(Color.ink)
            RoundedRectangle(cornerRadius: corner - 3).fill(back).padding(3)
            Tail(at: tail, half: half * 0.78, drop: drop * 0.78, up: 4.2).fill(back)
        }
    }
}

private struct Tail: Shape {
    let at: CGFloat
    let half: CGFloat
    let drop: CGFloat
    let up: CGFloat

    func path(in rect: CGRect) -> Path {
        let x = rect.width * at, top = rect.maxY - up
        return Path { path in path.addLines([CGPoint(x: x - half, y: top), CGPoint(x: x + half, y: top), CGPoint(x: x, y: top + drop)]) }
    }
}

private struct Dots: View {
    let ink: Color

    var body: some View {
        TimelineView(.animation) { time in
            HStack(spacing: 8) {
                ForEach(0..<3) { i in
                    let at = (time.date.timeIntervalSinceReferenceDate / 1.1 - Double(i) * 0.16).truncatingRemainder(dividingBy: 1)
                    let up = at < 0.8 ? sin(at / 0.8 * .pi) : 0
                    Circle().fill(ink).frame(width: 11, height: 11).opacity(0.25 + 0.75 * up).offset(y: -4 * up)
                }
            }
        }
        .frame(height: 25)
    }
}

// MARK: - The whole chat

private struct History: View {
    let times: Times
    let ghost: Ghost
    let messages: [ChatMessage]

    var body: some View {
        let lastOfHers = messages.lastIndex { $0.who == .bot }
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(Array(messages.enumerated()), id: \.offset) { i, message in
                    if let time = message.t, i == 0 || !(messages[i - 1].t.map { times.sameDay($0, time) } ?? false) {
                        Text(verbatim: times.dayLabel(time)).font(.caption2).foregroundStyle(Color.ink.opacity(0.72)).padding(.horizontal, 12).padding(.vertical, 4).background(.white.opacity(0.78), in: .rect(cornerRadius: 8))
                    }
                    line(message, isLast: i == lastOfHers)
                }
            }
            .padding(12)
        }
        .defaultScrollAnchor(.bottom)
    }

    private func line(_ message: ChatMessage, isLast: Bool) -> some View {
        let isOwn = message.who == .user
        return HStack(alignment: .bottom, spacing: 8) {
            if isOwn { Spacer(minLength: 40) } else { Art("head-\(ghost.id)").frame(width: 28, height: 28).opacity(isLast ? 1 : 0).accessibilityHidden(true) }
            VStack(alignment: .trailing, spacing: 1) {
                Text(verbatim: message.text).font(.subheadline).foregroundStyle(Color.words).frame(alignment: .leading)
                if let time = message.t { Text(verbatim: times.time(time)).font(.caption2).foregroundStyle(Color.words.opacity(0.6)) }
            }
            .padding(.horizontal, 13).padding(.vertical, 8)
            .background(isOwn ? Color(hex: 0x4A5568) : Color(hex: 0x2F343F), in: .rect(cornerRadii: .init(topLeading: 14, bottomLeading: isOwn ? 14 : 4, bottomTrailing: isOwn ? 4 : 14, topTrailing: 14)))
            if !isOwn { Spacer(minLength: 28) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The message box

private struct Composer: View {
    let hint: String
    let send: String
    let accent: Color
    let onSend: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 11) {
            HStack(spacing: 8) {
                TextField("", text: $text, prompt: Text(verbatim: hint).foregroundStyle(Color(hex: 0x757575))).font(.custom(Font.comicName, fixedSize: 16)).foregroundStyle(Color.ink).tint(.ink)
                    .submitLabel(.send).focused($focused)
                    .onSubmit {
                        go()
                        focused = true // sending keeps the keyboard open
                    }
                    .onChange(of: text) { if text.count > Chat.maxMessage { text = String(text.prefix(Chat.maxMessage)) } }
                    .accessibilityLabel(hint)
                if text.count >= Chat.maxMessage * 3 / 4 {
                    Text(verbatim: "\(text.count)/\(Chat.maxMessage)").font(.custom(Font.comicName, fixedSize: 12)).foregroundStyle(text.count >= Chat.maxMessage ? Color(hex: 0xC0392B) : Color(hex: 0x6B7280))
                }
            }
            .padding(.horizontal, 17).frame(height: 50).background(.white, in: .capsule).overlay { Capsule().strokeBorder(Color.ink, lineWidth: 3) }
            .background { Capsule().fill(.black.opacity(0.55)).offset(x: 3, y: 3) }
            .contentShape(.capsule).onTapGesture { focused = true }
            Button(action: go) {
                Icon("send-horizontal", size: 22).foregroundStyle(Color.ink).offset(x: 1).frame(width: 50, height: 50).background(accent, in: .circle).overlay { Circle().strokeBorder(Color.ink, lineWidth: 3) }
                    .background { Circle().fill(.black.opacity(0.55)).offset(x: 3, y: 3) }
            }
            .buttonStyle(.plain).accessibilityLabel(send)
        }
        .padding(.trailing, 3)
    }

    private func go() {
        if text.trimmingCharacters(in: .whitespaces).isEmpty { return }
        onSend(text)
        text = ""
    }
}
