import SwiftUI

struct Root: View {
    let model: AppModel
    @Environment(\.scenePhase) private var phase
    /// Counts the taps on the Whispers tab while it is open.
    @State private var again = 0

    var body: some View {
        let t = model.t
        let place = Binding { model.place } set: { value in
            if value == model.place {
                if value == .whispers, model.paths[value, default: []].isEmpty { again += 1 }
                model.paths[value] = []
            }
            model.place = value
        }
        TabView(selection: place) {
            page(.chats) { ChatList(model: model) }.tabItem { Label { Text(verbatim: t("tabChats")) } icon: { Image("message-circle") } }.tag(Place.chats)
            page(.whispers) { FeedPage(model: model, again: again) }.tabItem { Label { Text(verbatim: t("tabWhispers")) } icon: { Image("wind") } }
                .badge(model.isUnread && model.place != .whispers ? Text(verbatim: "•") : nil).tag(Place.whispers)
            page(.me) { MePage(model: model) }.tabItem { Label { Text(verbatim: t("tabMe")) } icon: { Image("user-round") } }.tag(Place.me)
        }
        .overlay(alignment: .top) { Toast(model: model) }
        // looks for new whispers while the app is open, whatever page is shown
        .task(id: phase) {
            while phase == .active, !Task.isCancelled {
                await model.checkNew()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private func page(_ place: Place, @ViewBuilder _ content: () -> some View) -> some View {
        NavigationStack(path: Binding { model.paths[place] ?? [] } set: { model.paths[place] = $0 }) {
            content().navigationDestination(for: Route.self) { route in
                switch route {
                case .chat(let ghost): ChatPage(model: model, ghost: ghost)
                case .profile(let ghost): ProfilePage(model: model, ghost: ghost)
                case .whisper(let n): WhisperPage(model: model, n: n)
                case .loved: LovedPage(model: model)
                case .room: RoomPage(model: model)
                case .privacy: PrivacyPage(model: model)
                }
            }
        }
    }
}

/// Good news, for a few seconds.
private struct Toast: View {
    let model: AppModel

    var body: some View {
        ZStack {
            if !model.toast.isEmpty {
                Button { model.toast = [] } label: {
                    VStack(alignment: .leading, spacing: 4) { ForEach(model.toast, id: \.self) { Text(verbatim: $0).multilineTextAlignment(.leading) } }
                        .font(.subheadline).foregroundStyle(Color.words).padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color.menu, in: .rect(cornerRadius: 16)).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.candle) }
                        .shadow(color: .black.opacity(0.4), radius: 10, y: 4)
                }
                .buttonStyle(.plain).padding(.horizontal, 20).padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: model.toast)
        .task(id: model.toast) {
            if model.toast.isEmpty { return }
            AccessibilityNotification.Announcement(model.toast.joined(separator: ". ")).post()
            try? await Task.sleep(for: .seconds(1.5 + 1.5 * Double(model.toast.count)))
            if !Task.isCancelled { model.toast = [] }
        }
    }
}

extension View {
    /// The back of a page, its title and the bar over it.
    func page(_ title: String) -> some View {
        background(Color.back).navigationTitle(Text(verbatim: title)).navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.back, for: .navigationBar).toolbarBackground(Color.row, for: .tabBar).toolbarBackground(.visible, for: .tabBar)
    }
}
