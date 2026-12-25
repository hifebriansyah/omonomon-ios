import Foundation

struct ChatMessage: Codable, Equatable, Sendable {
    enum Who: String, Codable { case user, bot }

    let who: Who
    let text: String
    let t: Millis?
    /// Not a real answer (she asks you to slow down), so she is not told about it later. Saved as "e", like on the website.
    var e: Bool?
    /// Her first line, never saved.
    var isGreeting = false

    private enum CodingKeys: String, CodingKey { case who, text, t, e }
}

enum Chat {
    static let maxSaved = 60
    static let maxMessage = 200
    static let historyTurns = 8

    /// What a ghost is told about the chat: complete pairs of a message and its answer, without greetings and errors.
    static func turns(_ messages: [ChatMessage]) -> [Turn] {
        var turns: [Turn] = []
        var said: String?
        for message in messages where !message.isGreeting && message.e != true {
            if message.who == .user {
                said = message.text
            } else if let text = said {
                turns += [.user(text), .ghost(message.text)]
                said = nil
            }
        }
        return turns
    }
}
