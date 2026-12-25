import Foundation
import Observation

enum Place: Hashable { case chats, whispers, me }

enum Route: Hashable {
    case chat(Ghost)
    case profile(Ghost)
    case whisper(Int)
    case loved, room, privacy
}

@MainActor
@Observable
final class AppModel {
    /// The feed. `failed`: the last load did not work. `waiting`: new ones that are not shown yet.
    struct Feed {
        var items: [Whisper] = []
        var more = false
        var isLoading = false
        var failed = false
        var waiting: [Whisper] = []
        var isLoaded = false
    }

    /// The comments under a whisper; `items` is nil until they are loaded. `status` is the key of a text.
    struct Remarks {
        var items: [Remark]?
        var status = ""
        var isSending = false
        var draft = ""
    }

    /// One whisper on its own page.
    enum Single {
        case loading, gone
        case found(Whisper)

        var whisper: Whisper? { if case .found(let whisper) = self { whisper } else { nil } }
    }

    let content = Content.load()
    @ObservationIgnored private let store: Store

    init(store: Store = Store()) {
        self.store = store
        lang = store.lang
        nickname = store.nickname
        standing = store.standing
        loved = store.loved
        seen = store.whisperSeen
        mine = Set(store.mine)
        chats = Dictionary(uniqueKeysWithValues: content.ghosts.map { ($0.id, store.chat($0.id)) })
        standing.begin(Day())
    }

    // MARK: - Where the visitor is

    var place = Place.whispers
    var paths: [Place: [Route]] = [:]

    func open(_ route: Route) {
        if paths[place]?.last != route { paths[place, default: []].append(route) }
    }

    func go(_ value: Place) {
        paths[value] = []
        place = value
    }

    // MARK: - Language, and the visitor

    private(set) var lang: Lang
    var t: Texts { content.texts(lang) }
    var times: Times { Times(lang: lang) }

    func choose(_ value: Lang) {
        lang = value
        store.lang = value
    }

    private(set) var nickname: String

    /// False when the name is not allowed.
    func rename(_ value: String) -> Bool {
        guard let name = Nickname.clean(value) else { return false }
        nickname = name
        store.nickname = name
        return true
    }

    // MARK: - Progress, and good news

    private(set) var standing: Standing { didSet { store.standing = standing } }
    var quests: [Quest] { Quest.of(Day(), content.ghosts) }

    /// Lines to show for a moment.
    var toast: [String] = []

    func buy(_ item: Item) -> Bool { standing.buy(item) }

    func wear(_ kind: Kind, _ id: String?) { standing.wear(kind, id) }

    private func tell(_ news: News, _ ghost: Ghost? = nil) {
        var lines: [String] = []
        if let level = news.level, let ghost { lines.append(t("bondLevelUp", ["name": ghost.name, "level": level, "title": t.title(level)])) }
        lines += news.quests.map { t("questDone", ["label": $0.text[lang], "candles": $0.reward]) }
        if news.allDone { lines.append(t("allQuestsDone", ["bonus": Quest.allDoneBonus])) }
        lines += news.badges.map { t("badgeUnlocked", ["name": t.badge($0).name]) }
        if !lines.isEmpty { toast = lines }
    }

    // MARK: - Chats

    private var chats: [String: [ChatMessage]]
    private var pending: [String: Int] = [:]
    private var failures = 0
    @ObservationIgnored private var greetings: [String: Int?] = [:]
    @ObservationIgnored private var moods: [String: Int] = [:]

    /// The time of an answer that has not been typed out on her stage yet, by ghost.
    @ObservationIgnored var untyped: [String: Millis] = [:]
    /// The ghosts whose greeting was typed out since the app started.
    @ObservationIgnored var greeted: Set<String> = []

    func isThinking(_ ghost: Ghost) -> Bool { pending[ghost.id, default: 0] > 0 }

    /// Your chat with her, without the greeting.
    func chat(_ ghost: Ghost) -> [ChatMessage] { chats[ghost.id] ?? [] }

    /// The greeting goes above the messages. From a certain bond on it is sometimes one of her own lines, the same one until the app is closed.
    func greeting(_ ghost: Ghost) -> ChatMessage {
        if greetings[ghost.id] == nil {
            greetings[ghost.id] = .some(standing.level(ghost.id) >= Levels.greeting && Bool.random() ? ghost.bondGreetings.en.indices.randomElement() : nil)
        }
        let own = (greetings[ghost.id] ?? nil).flatMap { ghost.bondGreetings[lang].indices.contains($0) ? ghost.bondGreetings[lang][$0] : nil }
        return ChatMessage(who: .bot, text: own ?? ghost.greeting[lang], t: min(store.firstSeen(ghost.id), chat(ghost).first?.t ?? .max), isGreeting: true)
    }

    /// The line under her name.
    func status(_ ghost: Ghost) -> String {
        if failures >= 3 { return content.trouble[lang] }
        guard standing.level(ghost.id) >= Levels.mood else { return ghost.status(lang) }
        let all = ghost.moods[lang]
        let pick = moods[ghost.id] ?? Int.random(in: 0..<all.count)
        moods[ghost.id] = pick
        return all[pick % all.count]
    }

    func historyOpen(_ ghost: Ghost) -> Bool { store.historyOpen(ghost.id) }

    func setHistoryOpen(_ ghost: Ghost, _ open: Bool) { store.setHistoryOpen(ghost.id, open) }

    func clearChat(_ ghost: Ghost) {
        chats[ghost.id] = []
        store.saveChat(ghost.id, [])
        store.setHistoryOpen(ghost.id, false)
        untyped[ghost.id] = nil
    }

    private func say(_ ghost: Ghost, _ message: ChatMessage) {
        let messages = Array((chat(ghost) + [message]).suffix(Chat.maxSaved))
        chats[ghost.id] = messages
        store.saveChat(ghost.id, messages)
    }

    /// The answer comes even when the visitor leaves her page meanwhile.
    func send(_ ghost: Ghost, _ text: String) {
        let said = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Chat.maxMessage))
        if said.isEmpty { return }
        let turns = Chat.turns(chat(ghost)).suffix(Chat.historyTurns) + [.user(said)]
        say(ghost, ChatMessage(who: .user, text: said, t: now()))
        tell(standing.chatted(ghost.id, Day(), content.ghosts), ghost)
        pending[ghost.id, default: 0] += 1
        Task {
            async let pause: Void? = try? Task.sleep(for: .milliseconds(Int.random(in: 600...1300))) // nobody answers at once
            var tooFast = false
            let reply: String
            do {
                reply = try await Api.chat(ghost.id, bond: standing.level(ghost.id), part: DayPart(at: now()), turns: Array(turns))
                failures = 0
            } catch {
                tooFast = (error as? Api.Refused)?.status == 429 // she says so herself, and nothing is broken
                if !tooFast { failures += 1 }
                reply = (tooFast ? ghost.busy : ghost.fallback)[lang].randomElement() ?? "..."
            }
            _ = await pause
            pending[ghost.id, default: 1] -= 1
            let time = now()
            untyped[ghost.id] = time
            say(ghost, ChatMessage(who: .bot, text: reply, t: time, e: tooFast ? true : nil))
        }
    }

    // MARK: - Whispers

    private(set) var feed = Feed()
    private var seen: Millis
    @ObservationIgnored private var asked = Date.distantPast

    /// There are whispers the visitor has not seen: the mark on the tab.
    var isUnread: Bool { ((feed.waiting.first ?? feed.items.first)?.t ?? 0) > seen }

    func markSeen() {
        guard let newest = feed.items.first?.t, newest > seen else { return }
        seen = newest
        store.whisperSeen = newest
    }

    private func known(_ list: [Whisper]) -> [Whisper] { list.filter { content.ghost($0.ghost) != nil } }

    /// The first page, or the next one.
    func loadMore() async {
        if feed.isLoading { return }
        feed.isLoading = true
        feed.failed = false
        do {
            let page = try await Api.whispers(before: feed.items.last?.n)
            asked = .now
            let have = Set(feed.items.map(\.n))
            feed.items += known(page.whispers).filter { !have.contains($0.n) }
            feed.more = page.more && !page.whispers.isEmpty
            feed.isLoaded = true
        } catch {
            feed.failed = true
        }
        feed.isLoading = false
    }

    /// Looks for newer whispers; they wait behind the "new whispers" button.
    func checkNew(fresh: Bool = false) async {
        standing.begin(Day()) // the app may stay open over midnight
        guard feed.isLoaded else { return await loadMore() }
        if !fresh, Date.now.timeIntervalSince(asked) < 20 { return }
        asked = .now
        guard let page = try? await Api.whispers(fresh: fresh) else { return } // offline: the next check may work
        let top = feed.items.first?.n ?? 0
        feed.waiting = known(page.whispers).filter { $0.n > top }
    }

    /// Puts the waiting whispers on top. So many that some in between are missing: the feed starts over with them.
    func showWaiting() {
        if feed.waiting.count >= Api.pageSize {
            feed.items = feed.waiting
            feed.more = true
        } else {
            feed.items = feed.waiting + feed.items
        }
        feed.waiting = []
        markSeen()
    }

    private(set) var singles: [Int: Single] = [:]

    func openWhisper(_ n: Int) async {
        let known = feed.items.first { $0.n == n } ?? singles[n]?.whisper
        singles[n] = known.map(Single.found) ?? .loading
        do {
            if let whisper = try await Api.whisper(n) {
                singles[n] = .found(whisper)
                change(whisper)
            } else if known == nil {
                singles[n] = .gone
            }
        } catch {
            if known == nil { singles[n] = .gone }
        }
    }

    private func change(_ whisper: Whisper) {
        if let i = feed.items.firstIndex(where: { $0.n == whisper.n }) { feed.items[i] = whisper }
        if singles[whisper.n]?.whisper != nil { singles[whisper.n] = .found(whisper) }
    }

    // MARK: - Love

    private(set) var loved: [Whisper] { didSet { store.loved = loved } }
    @ObservationIgnored private var loveTasks: [Int: Task<Void, Never>] = [:]
    /// Whether the server has your love, by whisper.
    @ObservationIgnored private var sent: [Int: Bool] = [:]
    /// Loves of others, once the server told them.
    private var others: [Int: Int] = [:]

    func isLoved(_ whisper: Whisper) -> Bool { loved.contains { $0.n == whisper.n } }

    func loves(_ whisper: Whisper) -> Int {
        let mine = isLoved(whisper)
        if sent[whisper.n] == nil { sent[whisper.n] = mine }
        // the count in the feed has your own love in it when the server knew of it
        return (others[whisper.n] ?? max(0, whisper.loves - (sent[whisper.n] == true ? 1 : 0))) + (mine ? 1 : 0)
    }

    private func setLoved(_ whisper: Whisper, _ value: Bool) { loved = (value ? [whisper] : []) + loved.filter { $0.n != whisper.n } }

    /// Shown at once; only the last of several quick taps is sent. It is undone when the server cannot be reached.
    func love(_ whisper: Whisper) {
        let n = whisper.n
        let value = !isLoved(whisper)
        others[n] = loves(whisper) - (value ? 0 : 1)
        setLoved(whisper, value)
        let before = loveTasks[n]
        before?.cancel()
        loveTasks[n] = Task {
            try? await Task.sleep(for: .milliseconds(500))
            await before?.value // what is on its way goes first: then `sent` is right
            if Task.isCancelled || sent[n] == value { return }
            do {
                let device = store.device
                // a further tap stops this task, not a request that has left
                let count = try await Task { try await Api.love(n, value, device: device) }.value
                sent[n] = value
                others[n] = max(0, count - (value ? 1 : 0))
                if value { tell(standing.loved()) }
            } catch {
                if !Task.isCancelled { setLoved(whisper, sent[n] == true) }
            }
        }
    }

    // MARK: - Comments

    private(set) var remarks: [Int: Remarks] = [:]
    private(set) var mine: Set<Int>

    private func count(_ whisper: Whisper, _ by: Int) {
        guard var now = feed.items.first(where: { $0.n == whisper.n }) ?? singles[whisper.n]?.whisper else { return }
        now.comments = max(0, now.comments + by)
        change(now)
    }

    func draft(_ n: Int, _ text: String) { remarks[n, default: Remarks()].draft = String(text.prefix(Chat.maxMessage)) }

    func loadComments(_ n: Int) async {
        do {
            let items = try await Api.comments(n)
            if remarks[n]?.isSending == true { return }
            remarks[n, default: Remarks()].items = items
            remarks[n]?.status = ""
        } catch {
            if !(error is CancellationError), remarks[n]?.items == nil { remarks[n, default: Remarks()].status = "commentLoadError" }
        }
    }

    /// The comment is there at once, the ghost's answer follows. A refused comment is taken off again and its text goes back into the box.
    func comment(_ whisper: Whisper) {
        let n = whisper.n
        var state = remarks[n] ?? Remarks()
        let said = state.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if said.isEmpty || state.isSending { return }
        let author = nickname
        state.items = (state.items ?? []) + [Remark(n: Remark.pending, author: author, body: said, t: now())]
        state.draft = ""
        state.isSending = true
        state.status = "commentThinking"
        remarks[n] = state
        count(whisper, 1)
        Task {
            let result = await Api.comment(n, said, nickname: author, device: store.device)
            var state = remarks[n] ?? Remarks()
            state.isSending = false
            state.items?.removeAll { $0.n == Remark.pending }
            switch result {
            case .done(let posted, let reply):
                mine.insert(posted.n)
                store.mine = mine.sorted()
                state.items = (state.items ?? []) + [posted] + (reply.map { [$0] } ?? [])
                state.status = ""
                if reply != nil { count(whisper, 1) }
                tell(standing.commented())
            case .refused(let reason):
                if state.draft.isEmpty { state.draft = said }
                state.status = reason
                count(whisper, -1)
            }
            remarks[n] = state
        }
    }

    func deleteComment(_ whisper: Whisper, _ remark: Remark) async {
        guard (try? await Api.deleteComment(remark.n, device: store.device)) != nil else { return }
        mine.remove(remark.n)
        store.mine = mine.sorted()
        if let i = remarks[whisper.n]?.items?.firstIndex(where: { $0.n == remark.n }) { remarks[whisper.n]?.items?[i].deleted = true }
        count(whisper, -1)
    }
}
