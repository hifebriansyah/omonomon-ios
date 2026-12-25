import Foundation

/// Everything the app keeps on the phone. The names and shapes are the website's (app/lib/storage.ts).
@MainActor
struct Store {
    let defaults: UserDefaults

    init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// Something saved that cannot be read counts as not there.
    private func read<T: Decodable>(_ key: String) -> T? { defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }

    private func save(_ key: String, _ value: some Encodable) { defaults.set(try? JSONEncoder().encode(value), forKey: key) }

    /// The chosen language; until then the phone's: Indonesian or else English.
    var lang: Lang {
        get { defaults.string(forKey: "ghostlang").flatMap(Lang.init) ?? (Locale.preferredLanguages.first?.hasPrefix("id") == true ? .id : .en) }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "ghostlang") }
    }

    func chat(_ ghost: String) -> [ChatMessage] { read("ghostchat:v1:\(ghost)") ?? [] }

    func saveChat(_ ghost: String, _ messages: [ChatMessage]) {
        if messages.isEmpty { defaults.removeObject(forKey: "ghostchat:v1:\(ghost)") } else { save("ghostchat:v1:\(ghost)", messages) }
    }

    /// Whether a chat was left with its history open.
    func historyOpen(_ ghost: String) -> Bool { defaults.bool(forKey: "ghostmode:v1:\(ghost)") }

    func setHistoryOpen(_ ghost: String, _ open: Bool) { defaults.set(open, forKey: "ghostmode:v1:\(ghost)") }

    /// When this visitor first met a ghost: the time of her greeting.
    func firstSeen(_ ghost: String) -> Millis {
        let key = "ghostseen:v1:\(ghost)"
        if defaults.object(forKey: key) == nil { defaults.set(now(), forKey: key) }
        return Millis(defaults.integer(forKey: key))
    }

    var standing: Standing {
        get { read("ghostgame:v1") ?? Standing() }
        nonmutating set { save("ghostgame:v1", newValue) }
    }

    /// The loved whispers with their texts, newest love first: the feed may forget them, this list does not.
    var loved: [Whisper] {
        get { read("ghostloved:v1") ?? [] }
        nonmutating set { save("ghostloved:v1", Array(newValue.prefix(200))) }
    }

    /// The time of the newest whisper that was seen.
    var whisperSeen: Millis {
        get { Millis(defaults.integer(forKey: "ghostwhisper:seen")) }
        nonmutating set { defaults.set(newValue, forKey: "ghostwhisper:seen") }
    }

    /// The name beside your comments.
    var nickname: String {
        get {
            if let name = defaults.string(forKey: "ghostnick") { return name }
            let name = Nickname.random()
            defaults.set(name, forKey: "ghostnick")
            return name
        }
        nonmutating set { defaults.set(newValue, forKey: "ghostnick") }
    }

    /// A random id, sent with comments and loves so that you can take them back; the server keeps only a hash of it.
    var device: String {
        if let id = defaults.string(forKey: "ghostdevice") { return id }
        let id = UUID().uuidString.replacing("-", with: "").lowercased()
        defaults.set(id, forKey: "ghostdevice")
        return id
    }

    /// The numbers of your own comments.
    var mine: [Int] {
        get { read("ghostmine") ?? [] }
        nonmutating set { save("ghostmine", Array(newValue.suffix(300))) }
    }
}

enum Nickname {
    private static let adjectives = ["Sleepy", "Quiet", "Foggy", "Dusty", "Silver", "Moonlit", "Tiny", "Shy", "Cold", "Cozy", "Drowsy", "Pale"]
    private static let nouns = ["Moth", "Lantern", "Candle", "Owl", "Bat", "Kitten", "Petal", "Pumpkin", "Raven", "Spider", "Willow", "Cobweb"]

    static func random() -> String { "\(adjectives.randomElement()!) \(nouns.randomElement()!) \(Int.random(in: 10...99))" }

    /// The cleaned nickname, or nil when it is not allowed.
    static func clean(_ value: String) -> String? {
        let name = value.replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
        return name.wholeMatch(of: /[\p{L}\p{N} _-]{2,24}/) == nil ? nil : name
    }
}

/// The address a whisper is shared as; the website gives it its own preview.
func shareAddress(_ whisper: Whisper, _ slug: String, _ lang: Lang) -> URL {
    URL(string: "\(Content.site)/whispers/\(slug)/?n=\(whisper.n)\(lang == .en ? "&lang=en" : "")")!
}
