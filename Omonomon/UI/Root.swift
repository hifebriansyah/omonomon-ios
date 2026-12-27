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
                case .privacy: PrivacyPage(model: model)
                }
            }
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
