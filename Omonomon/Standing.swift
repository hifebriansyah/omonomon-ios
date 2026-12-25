import Foundation

// The rules of app/features/games/progress.ts, quests.ts, achievements.ts and cosmetics.ts of the website, without the games: candles, bond XP,
// quests, the streak, badges and the shop. What is saved has the same shape as there (ghostgame:v1).

/// How far the visitor is.
struct Standing: Codable, Equatable {
    /// What counts today only.
    struct Daily: Codable, Equatable {
        var date = ""
        var messages = 0
        var chatWith: [String: Int] = [:]
        var chatXp: [String: Int] = [:]
        var bondXp = 0
        var done: [String] = []
    }

    struct Streak: Codable, Equatable {
        var count = 0
        var last = ""
    }

    struct Social: Codable, Equatable {
        var comments = 0
        var loves = 0
    }

    /// All candles ever earned; what is left is `balance`.
    var candles = 0
    var spent = 0
    var owned: [String] = []
    /// What is worn, by `Kind`.
    var equipped: [String: String] = [:]
    /// Bond XP by ghost.
    var bond: [String: Int] = [:]
    var streak = Streak()
    var bestStreak = 0
    var badges: [String] = []
    var social = Social()
    var daily = Daily()

    var balance: Int { max(0, candles - spent) }

    func level(_ ghost: String) -> Int { Levels.of(bond[ghost] ?? 0) }

    func worn(_ kind: Kind) -> String? { equipped[kind.rawValue].flatMap { $0.isEmpty || $0 == "none" ? nil : $0 } }

    /// The streak still counts when its last day was yesterday.
    func streak(on day: Day) -> Int { [day.text, day.plus(-1).text].contains(streak.last) ? streak.count : 0 }

    /// Today's counters start again on a new day.
    mutating func begin(_ day: Day) {
        if daily.date != day.text { daily = Daily(date: day.text) }
    }
}

enum Levels {
    /// The XP a level starts at, from level 1 on.
    static let starts = [0, 50, 120, 210, 320, 450, 600, 770, 960, 1170]
    static let greeting = 2 // from here on she sometimes greets you with a line of her own
    static let mood = 4 // ... and her status line shows her mood
    static let stage = 5 // ... and her stage has her own look
    static let ribbon = 8 // ... and her ribbon frame is yours

    static func of(_ xp: Int) -> Int { (starts.lastIndex { xp >= $0 } ?? 0) + 1 }

    /// How far through the current level, 0 to 1.
    static func part(_ xp: Int) -> Double {
        let level = of(xp)
        guard level < starts.count else { return 1 }
        return Double(xp - starts[level - 1]) / Double(starts[level] - starts[level - 1])
    }
}

// MARK: - Quests

struct Quest: Identifiable, Equatable {
    enum Count { case messages, chatWith, bondXp }

    static let allDoneBonus = 10

    var id: String
    let counts: Count
    let target: Int
    let reward: Int
    var text: Both<String>
    var ghost: String?

    func have(_ daily: Standing.Daily) -> Int {
        switch counts {
        case .messages: daily.messages
        case .chatWith: daily.chatWith[ghost ?? ""] ?? 0
        case .bondXp: daily.bondXp
        }
    }

    // The website has a third row, about the games. The number of the row is part of a quest's id.
    private static let rows: [(Int, [Quest])] = [
        (0, [
            Quest(id: "", counts: .messages, target: 3, reward: 5, text: Both(en: "Send 3 messages", id: "Kirim 3 pesan")),
            Quest(id: "", counts: .chatWith, target: 2, reward: 5, text: Both(en: "Send 2 messages to {name}", id: "Kirim 2 pesan ke {name}")),
            Quest(id: "", counts: .messages, target: 5, reward: 6, text: Both(en: "Send 5 messages", id: "Kirim 5 pesan")),
        ]),
        (2, [
            Quest(id: "", counts: .bondXp, target: 20, reward: 5, text: Both(en: "Earn 20 bond XP", id: "Dapatkan 20 XP ikatan")),
            Quest(id: "", counts: .bondXp, target: 30, reward: 6, text: Both(en: "Earn 30 bond XP", id: "Dapatkan 30 XP ikatan")),
            Quest(id: "", counts: .bondXp, target: 40, reward: 8, text: Both(en: "Earn 40 bond XP", id: "Dapatkan 40 XP ikatan")),
        ]),
    ]

    /// The quests of a day: the same for everyone, picked from the date.
    static func of(_ day: Day, _ ghosts: [Ghost]) -> [Quest] {
        rows.map { row, pool in
            let i = (day.number + row) % pool.count
            var quest = pool[i]
            quest.id = "q\(row)\(i)"
            if quest.counts == .chatWith, !ghosts.isEmpty {
                let ghost = ghosts[day.number % ghosts.count]
                quest.ghost = ghost.id
                quest.text = Both(en: quest.text.en.replacing("{name}", with: ghost.name), id: quest.text.id.replacing("{name}", with: ghost.name))
            }
            return quest
        }
    }
}

// MARK: - Badges

/// The badges that can be earned without the games.
enum Badge {
    private static let house = ["1", "2", "3", "4"]

    static var all: [(id: String, rule: (Standing) -> Bool)] {
        [
            ("streak-3", { $0.bestStreak >= 3 }),
            ("streak-7", { $0.bestStreak >= 7 }),
            ("streak-14", { $0.bestStreak >= 14 }),
            ("candles-100", { $0.candles >= 100 }),
            ("candles-500", { $0.candles >= 500 }),
            ("candles-1000", { $0.candles >= 1000 }),
            ("comments-10", { $0.social.comments >= 10 }),
            ("first-love", { $0.social.loves >= 1 }),
            ("bond-3-all", { s in house.allSatisfy { s.level($0) >= 3 } }),
            ("bond-10", { s in s.bond.values.contains { Levels.of($0) >= 10 } }),
            ("bond-5", { s in s.bond.values.contains { Levels.of($0) >= 5 } }),
            ("bond-5-all", { s in house.allSatisfy { s.level($0) >= 5 } }),
        ]
    }

    static let ribbons = house.map { "frame-ribbon-\($0)" }
}

// MARK: - What happens

/// Good news to tell the visitor.
struct News: Equatable {
    var level: Int?
    var quests: [Quest] = []
    var allDone = false
    var badges: [String] = []
}

extension Standing {
    private static let xpPerMessage = 2
    private static let dailyChatXp = 20 // for one ghost

    private mutating func settle() -> [String] {
        let earned = Badge.all.filter { !badges.contains($0.id) && $0.rule(self) }.map(\.id)
        badges += earned
        owned += Badge.ribbons.filter { !owned.contains($0) && level(String($0.suffix(1))) >= Levels.ribbon }
        return earned
    }

    /// A message to a ghost: a little bond XP, and the quests go on.
    mutating func chatted(_ ghost: String, _ day: Day, _ ghosts: [Ghost]) -> News {
        var news = News()
        let before = level(ghost)
        begin(day)
        let had = daily.chatXp[ghost] ?? 0
        let xp = min(Self.xpPerMessage, max(0, Self.dailyChatXp - had))
        daily.messages += 1
        daily.chatWith[ghost, default: 0] += 1
        if xp > 0 {
            bond[ghost, default: 0] += xp
            daily.chatXp[ghost] = had + xp
            daily.bondXp += xp
        }

        let quests = Quest.of(day, ghosts)
        news.quests = quests.filter { !daily.done.contains($0.id) && $0.have(daily) >= $0.target }
        daily.done += news.quests.map(\.id)
        candles += news.quests.map(\.reward).reduce(0, +)
        if !news.quests.isEmpty, !daily.done.contains("all"), quests.allSatisfy({ daily.done.contains($0.id) }) {
            news.allDone = true
            daily.done.append("all")
            candles += Quest.allDoneBonus
        }
        // the first finished quest of a day keeps the streak, or starts one
        if !news.quests.isEmpty, streak.last != day.text {
            streak = Streak(count: streak.last == day.plus(-1).text ? streak.count + 1 : 1, last: day.text)
            bestStreak = max(bestStreak, streak.count)
        }
        news.badges = settle()
        if level(ghost) > before { news.level = level(ghost) }
        return news
    }

    mutating func commented() -> News {
        social.comments += 1
        return News(badges: settle())
    }

    mutating func loved() -> News {
        social.loves += 1
        return News(badges: settle())
    }

    // MARK: the shop

    /// False when there are not enough candles (or it is already owned). A new look is worn at once.
    mutating func buy(_ item: Item) -> Bool {
        guard let price = item.price, !owned.contains(item.id), balance >= price else { return false }
        spent += price
        owned.append(item.id)
        if item.kind != .room { equipped[item.kind.rawValue] = item.id }
        return true
    }

    /// Wears an owned look, or none with nil.
    mutating func wear(_ kind: Kind, _ id: String?) {
        if id == nil || owned.contains(id!) { equipped[kind.rawValue] = id ?? "none" }
    }
}

enum Kind: String, CaseIterable {
    case stage, bubble, frame, room

    /// The key of its name.
    var title: String { "shop" + rawValue.capitalized }
}

/// `price` is nil for a reward: it is in the shop only once it is yours.
struct Item: Identifiable {
    let id: String
    let kind: Kind
    let price: Int?

    static let all: [Item] = [
        Item(id: "stage-stripes", kind: .stage, price: 60),
        Item(id: "stage-grid", kind: .stage, price: 80),
        Item(id: "stage-stars", kind: .stage, price: 120),
        Item(id: "stage-dusk", kind: .stage, price: 180),
        Item(id: "bubble-mint", kind: .bubble, price: 50),
        Item(id: "bubble-rose", kind: .bubble, price: 50),
        Item(id: "bubble-sky", kind: .bubble, price: 50),
        Item(id: "bubble-night", kind: .bubble, price: 150),
        Item(id: "frame-gold", kind: .frame, price: 100),
        Item(id: "frame-ember", kind: .frame, price: 120),
        Item(id: "frame-moon", kind: .frame, price: 150),
        Item(id: "frame-rainbow", kind: .frame, price: 250),
        Item(id: "furn-lamp", kind: .room, price: 60),
        Item(id: "furn-rug", kind: .room, price: 80),
        Item(id: "furn-poster", kind: .room, price: 70),
        Item(id: "furn-plant", kind: .room, price: 70),
        Item(id: "furn-window", kind: .room, price: 120),
        Item(id: "furn-bed", kind: .room, price: 150),
    ] + Badge.ribbons.map { Item(id: $0, kind: .frame, price: nil) }
}
