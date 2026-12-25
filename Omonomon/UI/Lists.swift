import SwiftUI

// MARK: - The chat list

struct ChatList: View {
    let model: AppModel
    @State private var clearing: Ghost?

    /// The newest chat first; ghosts without one below, in their usual order.
    private var ghosts: [Ghost] {
        func time(_ ghost: Ghost) -> Millis { model.chat(ghost).last.map { $0.t ?? 0 } ?? -1 }
        return model.content.ghosts.enumerated().sorted { (-time($0.element), $0.offset) < (-time($1.element), $1.offset) }.map(\.element)
    }

    var body: some View {
        let t = model.t
        ScrollView {
            VStack(spacing: 0) {
                ForEach(ghosts) { row($0) }
                NavigationLink(value: Route.privacy) { Text(verbatim: t("mePrivacy")).font(.caption).foregroundStyle(Color.muted).padding(14).contentShape(.rect) }.buttonStyle(.plain).padding(.top, 8)
            }
            .frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        }
        .page("Omon Omon")
        .confirmationDialog(clearing.map { t("clearConfirm", ["name": $0.name]) } ?? "", isPresented: Binding { clearing != nil } set: { if !$0 { clearing = nil } }, titleVisibility: .visible, presenting: clearing) { ghost in
            Button(t("clearChat"), role: .destructive) { model.clearChat(ghost) }
            Button(t.cancel, role: .cancel) {}
        }
    }

    private func row(_ ghost: Ghost) -> some View {
        let t = model.t
        let last = model.chat(ghost).last
        let time = last != nil ? last?.t : model.greeting(ghost).t
        return HStack(spacing: 0) {
            NavigationLink(value: Route.chat(ghost)) {
                HStack(spacing: 12) {
                    Face(ghost: ghost, size: 50, line: 2)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            (Text(verbatim: ghost.name).font(.headline) + Text(verbatim: " ·  \(ghost.status(model.lang))").font(.footnote).foregroundStyle(Color.muted)).lineLimit(1)
                            Spacer(minLength: 0)
                            if let time { Text(verbatim: model.times.short(time)).font(.caption).foregroundStyle(Color.muted).fixedSize() }
                        }
                        Text(verbatim: last.map { $0.who == .user ? "\(t("you")) \($0.text)" : $0.text } ?? ghost.greeting[model.lang]).font(.subheadline).foregroundStyle(Color.preview).lineLimit(1)
                    }
                }
                .padding(.leading, 16).padding(.vertical, 11).contentShape(.rect)
            }
            .buttonStyle(.plain)
            Menu {
                Button(role: .destructive) { clearing = ghost } label: { Label { Text(verbatim: t("clearChat")) } icon: { Image("trash-2") } }.disabled(last == nil)
            } label: { Icon("ellipsis-vertical").foregroundStyle(Color.muted).frame(width: 44, height: 56).contentShape(.rect) }
                .accessibilityLabel("\(t("moreOptions")): \(ghost.name)")
        }
        .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
    }
}

// MARK: - A ghost's profile

struct ProfilePage: View {
    let model: AppModel
    let ghost: Ghost
    @State private var whispers: [Whisper]?
    @State private var failed = false
    @State private var opened: Set<Int> = []

    var body: some View {
        let t = model.t
        let level = model.standing.level(ghost.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Color.clear.aspectRatio(3, contentMode: .fit)
                    .background { Canvas { context, size in
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(mix: ghost.hex, 0.3, 0x1B1D23)))
                        context.fill(.bands(size, 25, 51, down: false), with: .color(Color(mix: ghost.hex, 0.45, 0x1B1D23)))
                    } }
                    .overlay { Text(verbatim: ghost.name).font(.comic(22)).foregroundStyle(.white) }
                    .clipShape(.rect(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.ink, lineWidth: 3) }.accessibilityHidden(true)
                HStack(spacing: 16) {
                    Face(ghost: ghost, size: 76, line: 3, isHead: true, frame: model.standing.worn(.frame))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: ghost.name).font(.title3.bold()).foregroundStyle(Color.words).accessibilityAddTraits(.isHeader)
                        Text(verbatim: ghost.tagline(model.lang)).font(.subheadline).foregroundStyle(Color.muted)
                    }
                    .padding(.top, 30)
                }
                .padding(.horizontal, 12).padding(.top, -36)
                Text(verbatim: ghost.description(model.lang)).foregroundStyle(Color.words).lineSpacing(3)
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: "\(t("bond")) \(level) · \(t.title(level))").font(.footnote).foregroundStyle(Color.muted)
                    Bar(part: Levels.part(model.standing.bond[ghost.id] ?? 0), color: ghost.color)
                }
                NavigationLink(value: Route.chat(ghost)) {
                    Text(verbatim: t("chatWith", ["name": ghost.name])).bold().foregroundStyle(Color.ink).padding(.horizontal, 18).frame(minHeight: 44).background(ghost.color, in: .capsule)
                }
                .buttonStyle(.plain)

                Heading(t("profileStories"))
                ForEach(model.content.stories[ghost.id] ?? [], id: \.level) { story in
                    if level >= story.level {
                        DisclosureGroup(isExpanded: Binding { opened.contains(story.level) } set: { if $0 { opened.insert(story.level) } else { opened.remove(story.level) } }) {
                            Text(verbatim: story.text[model.lang]).font(.subheadline).foregroundStyle(Color.soft).lineSpacing(3).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                        } label: { Text(verbatim: story.title[model.lang]).font(.comic(16)).foregroundStyle(Color.words) }
                            .padding(12).background(Color.panel, in: .rect(cornerRadius: 10))
                    } else {
                        Text(verbatim: t("meStoryLocked", ["level": story.level])).font(.footnote).italic().foregroundStyle(Color.muted)
                    }
                }

                Heading(t("profileWhispers"))
                if failed || whispers?.isEmpty != false {
                    Text(verbatim: t(failed ? "whisperError" : whispers == nil ? "loadingWord" : "whisperNone")).font(.subheadline).foregroundStyle(Color.muted)
                }
                ForEach(whispers ?? []) { whisper in
                    NavigationLink(value: Route.whisper(whisper.n)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: whisper.text[model.lang]).foregroundStyle(Color.words).multilineTextAlignment(.leading)
                            Text(verbatim: model.times.short(whisper.t)).font(.caption).foregroundStyle(Color.muted)
                        }
                        .padding(.leading, 15).padding(.trailing, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.panel).overlay(alignment: .leading) { ghost.color.frame(width: 3) }.clipShape(.rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
                Button { model.go(.whispers) } label: { Text(verbatim: t("allWhispers")).font(.subheadline).foregroundStyle(Color.link).frame(minHeight: 44) }.buttonStyle(.plain)
            }
            .padding(.horizontal, 14).padding(.vertical, 6).frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        }
        .page(ghost.name)
        .task {
            if whispers != nil { return }
            do { whispers = try await Array(Api.whispers().whispers.filter { $0.ghost == ghost.id }.prefix(3)) } catch { failed = !Task.isCancelled }
        }
    }
}

// MARK: - Privacy

/// The app's own words about privacy (Data/privacy.json): the website's page speaks of ads, sign-in and browsers.
struct PrivacyPage: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(model.content.privacy[model.lang.rawValue] ?? [], id: \.self) { part in
                    Text(verbatim: part.title).font(.headline).foregroundStyle(Color.words).padding(.top, 14).accessibilityAddTraits(.isHeader)
                    ForEach(part.lines, id: \.self) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            if part.lines.count > 1 { Text(verbatim: "•").foregroundStyle(Color.muted).accessibilityHidden(true) }
                            Text(verbatim: line).foregroundStyle(Color.soft).lineSpacing(3)
                        }
                        .font(.subheadline)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24).frame(maxWidth: pageWidth, alignment: .leading).frame(maxWidth: .infinity)
        }
        .page(model.t("privacyTitle"))
    }
}
