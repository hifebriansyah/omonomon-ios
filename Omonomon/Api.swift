import Foundation

/// What a whisper is about: a page somewhere, with its picture.
struct Found: Codable, Hashable, Sendable {
    let url: String
    let title: String?
    let source: String?
    var thumb: String?

    /// The reel itself, when it is one on Instagram: without tracking, so that the Instagram app opens it.
    private var reel: String? {
        guard let match = url.firstMatch(of: /^https:\/\/www\.instagram\.com\/reels?\/([\w-]{5,20})\/?(?:embed\/?)?(?:[?#]|$)/) else { return nil }
        return String(match.1)
    }

    var isVideo: Bool { reel != nil }
    var target: URL? { URL(string: reel.map { "https://www.instagram.com/reel/\($0)/" } ?? url) }
    var from: String { source ?? URL(string: url)?.host() ?? url }
}

/// A short public post of a ghost. `text` falls back to English where there is no Indonesian.
struct Whisper: Codable, Identifiable, Hashable, Sendable {
    let n: Int
    let ghost: String
    let t: Millis
    let text: Both<String>
    let link: Found?
    var comments: Int
    var loves: Int
    var id: Int { n }

    private enum Keys: String, CodingKey { case n, ghost, t, text, link, comments, loves }
    private struct Words: Decodable {
        let en: String
        let id: String?
    }

    init(from decoder: Decoder) throws {
        let o = try decoder.container(keyedBy: Keys.self)
        n = try o.decode(Int.self, forKey: .n)
        ghost = try o.decode(String.self, forKey: .ghost)
        t = try o.decode(Millis.self, forKey: .t)
        let words = try o.decode(Words.self, forKey: .text)
        text = Both(en: words.en, id: words.id.flatMap { $0.isEmpty ? nil : $0 } ?? words.en)
        // only https addresses are used, whatever was sent
        var found = try? o.decodeIfPresent(Found.self, forKey: .link)
        if found?.url.hasPrefix("https://") != true { found = nil }
        if found?.thumb?.hasPrefix("https://") != true { found?.thumb = nil }
        link = found
        comments = try o.decodeIfPresent(Int.self, forKey: .comments) ?? 0
        loves = try o.decodeIfPresent(Int.self, forKey: .loves) ?? 0
    }
}

/// A comment under a whisper.
struct Remark: Decodable, Identifiable, Hashable, Sendable {
    /// The number of a comment that is still on its way.
    static let pending = -1

    let n: Int
    let byGhost: Bool
    let author: String
    let body: Both<String>
    var deleted: Bool
    let t: Millis
    var id: Int { n }

    private enum Keys: String, CodingKey { case n, kind, author, body, bodyId, deleted, t }

    init(n: Int, author: String, body: String, t: Millis) {
        (self.n, byGhost, self.author, self.body, deleted, self.t) = (n, false, author, Both(en: body, id: body), false, t)
    }

    init(from decoder: Decoder) throws {
        let o = try decoder.container(keyedBy: Keys.self)
        n = try o.decode(Int.self, forKey: .n)
        byGhost = try o.decode(String.self, forKey: .kind) == "ghost"
        author = try o.decodeIfPresent(String.self, forKey: .author) ?? ""
        let words = try o.decodeIfPresent(String.self, forKey: .body) ?? ""
        body = Both(en: words, id: try o.decodeIfPresent(String.self, forKey: .bodyId) ?? words)
        deleted = try o.decodeIfPresent(Bool.self, forKey: .deleted) ?? false
        t = try o.decode(Millis.self, forKey: .t)
    }
}

/// One message of what a ghost is told about the chat so far.
struct Turn: Encodable, Equatable, Sendable {
    let role: String
    let text: String

    static func user(_ text: String) -> Turn { Turn(role: "user", text: text) }
    static func ghost(_ text: String) -> Turn { Turn(role: "model", text: text) }
}

/// The website's two Workers (worker/api.js and worker/gemini.js there).
enum Api {
    static let pageSize = 20

    struct Refused: Error { let status: Int }
    struct Page: Decodable, Sendable {
        let whispers: [Whisper]
        let more: Bool
    }

    /// What came of a comment.
    enum Posted: Sendable {
        case done(Remark, reply: Remark?)
        /// The key of a text that says why.
        case refused(String)
    }

    /// Another server to try the debug build against: the environment variable OMON_SERVER.
    private static func base(_ address: String) -> String {
        #if DEBUG
            if let test = ProcessInfo.processInfo.environment["OMON_SERVER"] { return test }
        #endif
        return address
    }

    static func whispers(before: Int? = nil, fresh: Bool = false) async throws -> Page {
        // x= goes past the copy that is kept for two minutes
        try await read(send("GET", "/whispers?limit=\(pageSize)\(before.map { "&before=\($0)" } ?? "")\(fresh ? "&x=\(now())" : "")"))
    }

    /// Nil when it is gone.
    static func whisper(_ n: Int) async throws -> Whisper? {
        struct One: Decodable { let whisper: Whisper }
        let answer = try await send("GET", "/whispers/\(n)")
        if answer.status == 404 { return nil }
        let one: One = try read(answer)
        return one.whisper
    }

    static func comments(_ n: Int) async throws -> [Remark] {
        struct All: Decodable { let comments: [Remark] }
        let all: All = try await read(send("GET", "/whispers/\(n)/comments"))
        return all.comments
    }

    static func comment(_ n: Int, _ text: String, nickname: String, device: String) async -> Posted {
        struct Done: Decodable {
            let comment: Remark
            let reply: Remark?
        }
        struct Refusal: Decodable { let care: Bool? }
        guard let answer = try? await send("POST", "/whispers/\(n)/comments", ["text": text, "nickname": nickname, "device": device]) else { return .refused("commentError") }
        switch answer.status {
        case 200:
            guard let done = try? JSONDecoder().decode(Done.self, from: answer.data) else { return .refused("commentError") }
            return .done(done.comment, reply: done.reply)
        case 422:
            return .refused((try? JSONDecoder().decode(Refusal.self, from: answer.data))?.care == true ? "commentCare" : "commentRefused")
        case 429: return .refused("commentLimit")
        case 503: return .refused("commentLater")
        default: return .refused("commentError")
        }
    }

    static func deleteComment(_ n: Int, device: String) async throws {
        let answer = try await send("DELETE", "/comments/\(n)", ["device": device])
        if answer.status != 200 { throw Refused(status: answer.status) }
    }

    /// Gives the new number of loves.
    static func love(_ n: Int, _ loved: Bool, device: String) async throws -> Int {
        struct Count: Decodable { let loves: Int }
        let count: Count = try await read(send(loved ? "PUT" : "DELETE", "/whispers/\(n)/love", ["device": device]))
        return count.loves
    }

    /// A ghost's answer to the last of `turns`.
    static func chat(_ ghost: String, bond: Int, part: DayPart, turns: [Turn]) async throws -> String {
        struct Body: Encodable {
            let character: String
            let bond: Int
            let tod: String
            let messages: [Turn]
        }
        struct Reply: Decodable { let reply: String }
        let answer: Reply = try await read(send("POST", "/", Body(character: ghost, bond: bond, tod: part.rawValue, messages: turns), to: "https://geminimon.securhat.com", limit: 15))
        let text = answer.reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { throw URLError(.zeroByteResource) }
        return text
    }

    private static func read<T: Decodable>(_ answer: (status: Int, data: Data)) throws -> T {
        if answer.status != 200 { throw Refused(status: answer.status) }
        return try JSONDecoder().decode(T.self, from: answer.data)
    }

    private static func send(_ method: String, _ path: String, _ body: (any Encodable)? = nil, to address: String = "https://apimon.securhat.com", limit: Double = 40) async throws -> (status: Int, data: Data) {
        var request = URLRequest(url: URL(string: base(address) + path)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: limit)
        request.httpMethod = method
        request.setValue(Content.site, forHTTPHeaderField: "Origin") // the Workers only answer their own site (ALLOWED_ORIGINS)
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
    }
}
