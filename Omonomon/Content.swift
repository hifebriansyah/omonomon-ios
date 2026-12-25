import Foundation

enum Lang: String, CaseIterable, Sendable { case en, id }

/// A text (or a list of them) in both languages.
struct Both<T: Codable & Hashable & Sendable>: Codable, Hashable, Sendable {
    var en: T
    var id: T

    subscript(lang: Lang) -> T { lang == .id ? id : en }
}

/// One of the four ghosts (characters.json of the website). `id` is a number as text and never changes.
struct Ghost: Decodable, Identifiable, Hashable, Sendable {
    struct Seo: Decodable, Hashable, Sendable {
        struct Words: Decodable, Hashable, Sendable {
            let tagline: String
            let description: String
        }

        let tagline: String
        let description: String
        let id: Words
    }

    let id: String
    let name: String
    let slug: String
    let accent: String
    let status: String
    let statusId: String
    let greeting: Both<String>
    let bondGreetings: Both<[String]>
    let fallback: Both<[String]>
    let busy: Both<[String]>
    let moods: Both<[String]>
    let seo: Seo

    func status(_ lang: Lang) -> String { lang == .id ? statusId : status }
    func tagline(_ lang: Lang) -> String { lang == .id ? seo.id.tagline : seo.tagline }
    func description(_ lang: Lang) -> String { (lang == .id ? seo.id.description : seo.description).replacing("{name}", with: name) }

    static func == (a: Ghost, b: Ghost) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A ghost's story, open from bond `level` on.
struct Story: Decodable, Hashable, Sendable {
    let level: Int
    let title: Both<String>
    let text: Both<String>
}

/// A part of the privacy page.
struct PrivacyPart: Decodable, Hashable, Sendable {
    let title: String
    let lines: [String]
}

/// The texts of the website in one language (app/i18n).
struct Texts: Decodable, Sendable {
    let lang: Lang
    private let words: [String: String]
    private let badges: [String: [String]]
    private let shopItems: [String: String]
    private let titles: [String]

    private struct Key: CodingKey {
        let stringValue: String
        let intValue: Int? = nil
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: Key.self)
        words = all.allKeys.reduce(into: [:]) { $0[$1.stringValue] = try? all.decode(String.self, forKey: $1) }
        badges = try all.decode([String: [String]].self, forKey: Key(stringValue: "badges"))
        shopItems = try all.decode([String: String].self, forKey: Key(stringValue: "shopItems"))
        titles = try all.decode([String].self, forKey: Key(stringValue: "titles"))
        lang = words["tabWhispers"] == "Whispers" ? .en : .id
    }

    /// {{x}} in the text is filled in from `values`.
    func callAsFunction(_ key: String, _ values: KeyValuePairs<String, Any> = [:]) -> String {
        guard let text = words[key] else {
            assertionFailure("no text \(key)")
            return key
        }
        return values.reduce(text) { $0.replacing("{{\($1.key)}}", with: "\($1.value)") }
    }

    /// A text with a number in it, which may have another form for one.
    func count(_ key: String, _ count: Int) -> String { self(count == 1 && words[key + "_one"] != nil ? key + "_one" : key + "_other", ["count": count]) }

    func title(_ level: Int) -> String { titles.indices.contains(level - 1) ? titles[level - 1] : "" }

    /// A badge's name and how to get it.
    func badge(_ id: String) -> (name: String, how: String) { (badges[id]?.first ?? id, badges[id]?.last ?? "") }

    func item(_ id: String) -> String? { shopItems[id] }

    var cancel: String { lang == .id ? "Batal" : "Cancel" }
}

struct Content: Sendable {
    static let site = "https://omonomon.securhat.com"

    let ghosts: [Ghost]
    let trouble: Both<String>
    let stories: [String: [Story]]
    let privacy: [String: [PrivacyPart]]
    private let en: Texts
    private let id: Texts

    func texts(_ lang: Lang) -> Texts { lang == .id ? id : en }
    func ghost(_ id: String) -> Ghost? { ghosts.first { $0.id == id } }

    /// The files of Data/, which are part of the app: without them nothing works.
    static func load() -> Content {
        struct Characters: Decodable {
            let characters: [Ghost]
            let trouble: Both<String>
        }
        func read<T: Decodable>(_ name: String) -> T {
            do {
                return try JSONDecoder().decode(T.self, from: Data(contentsOf: Bundle.main.url(forResource: name, withExtension: "json")!))
            } catch {
                fatalError("\(name).json: \(error)")
            }
        }
        let characters: Characters = read("characters")
        return Content(ghosts: characters.characters, trouble: characters.trouble, stories: read("stories"), privacy: read("privacy"), en: read("text-en"), id: read("text-id"))
    }
}
