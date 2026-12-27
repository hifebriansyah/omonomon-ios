import Foundation
import Testing
import UIKit

@testable import Omonomon

private let content = Content.load()

struct RulesTests {
    @Test func copiedTextsAreComplete() {
        #expect(content.ghosts.map(\.name) == ["Pocomon", "Ngesomon", "Sundemon", "Kuntimon"])
        for lang in Lang.allCases {
            let t = content.texts(lang)
            #expect(t.lang == lang)
            #expect(content.privacy[lang.rawValue]?.isEmpty == false)
        }
        #expect(content.texts(.en).count("newWhispers", 1) == "1 new whisper")
        #expect(content.texts(.en)("chatWith", ["name": "Pocomon"]) == "Chat with Pocomon")
        for ghost in content.ghosts {
            #expect(!ghost.moods.en.isEmpty && !ghost.moods.id.isEmpty)
            #expect(content.stories[ghost.id]?.isEmpty == false)
        }
        for ghost in content.ghosts { for kind in ["face", "head", "stage"] { #expect(Bundle.main.url(forResource: "\(kind)-\(ghost.id)", withExtension: "webp") != nil) } }
        #expect(UIFont(name: "ComicNeue-Bold", size: 12) != nil)
    }

    @Test func nicknamesFollowTheServersRule() {
        #expect(Nickname.clean("  Moth   12 ") == "Moth 12")
        #expect(Nickname.clean("x") == nil)
        #expect(Nickname.clean("<b>hi</b>") == nil)
        for _ in 0..<50 { #expect(Nickname.clean(Nickname.random()) != nil) }
    }

    @Test func timesReadLikeOnTheWebsite() {
        let noon: Millis = 1_798_200_000_000 // 25 December 2026, 12:00 UTC
        let utc = TimeZone(identifier: "UTC")!
        let en = Times(lang: .en, zone: utc, clock: Locale(identifier: "en_US"), today: noon)
        #expect(en.short(noon) == "12:00 PM")
        #expect(en.short(noon - 86_400_000) == "Yesterday")
        #expect(en.short(noon - 3 * 86_400_000) == "Tuesday")
        #expect(en.short(noon - 30 * 86_400_000) == "25 Nov")
        let id = Times(lang: .id, zone: utc, today: noon)
        #expect(id.short(noon) == "12.00" && id.dayLabel(noon) == "Hari ini")
        #expect(DayPart(at: noon) == .evening && DayPart(at: noon + 3 * 3_600_000) == .night) // 19:00 and 22:00 in Jakarta
    }
}

struct ChatTests {
    @Test func aGhostIsToldOfAnsweredMessagesOnly() {
        let log = [
            ChatMessage(who: .bot, text: "hello", t: 1, isGreeting: true), ChatMessage(who: .user, text: "a", t: 2), ChatMessage(who: .bot, text: "wait", t: 3, e: true),
            ChatMessage(who: .user, text: "b", t: 4), ChatMessage(who: .bot, text: "c", t: 5),
        ]
        #expect(Chat.turns(log) == [.user("b"), .ghost("c")])
    }

    @MainActor @Test func whatIsSavedComesBack() throws {
        let defaults = try #require(UserDefaults(suiteName: "OmonomonTests"))
        defaults.removePersistentDomain(forName: "OmonomonTests")
        let store = Store(defaults)
        let chat = [ChatMessage(who: .user, text: "hai", t: 5), ChatMessage(who: .bot, text: "slow down", t: 6, e: true)]
        store.saveChat("1", chat)
        #expect(store.chat("1") == chat)
        store.saveChat("1", [])
        #expect(store.chat("1").isEmpty)
        #expect(store.nickname == store.nickname && store.device == store.device && store.device.count == 32)
        #expect(store.firstSeen("1") == store.firstSeen("1"))
        store.mine = [4, 9]
        #expect(store.mine == [4, 9])
    }

    /// An older version also kept progress: bond, candles and so on. It is not used any more, and nothing else is lost.
    @MainActor @Test func whatAnOlderVersionSavedIsKept() throws {
        let defaults = try #require(UserDefaults(suiteName: "OmonomonOldTests"))
        defaults.removePersistentDomain(forName: "OmonomonOldTests")
        let progress = Data(#"{"candles":120,"spent":50,"owned":["bubble-night"],"equipped":{"bubble":"bubble-night"},"bond":{"1":1200},"badges":["bond-5"]}"#.utf8)
        defaults.set(progress, forKey: "ghostgame:v1")
        defaults.set(Data(#"[{"who":"user","text":"hai","t":5},{"who":"bot","text":"halo","t":6}]"#.utf8), forKey: "ghostchat:v1:1")
        defaults.set(Data(#"[{"n":5,"ghost":"1","t":9,"comments":1,"loves":2,"text":{"en":"Hi","id":null},"link":null}]"#.utf8), forKey: "ghostloved:v1")
        defaults.set("Quiet Moth 12", forKey: "ghostnick")
        defaults.set("id", forKey: "ghostlang")
        let model = AppModel(store: Store(defaults))
        let ghost = try #require(model.content.ghost("1"))
        #expect(model.chat(ghost).map(\.text) == ["hai", "halo"])
        #expect(model.loved.map(\.n) == [5] && model.nickname == "Quiet Moth 12" && model.lang == .id)
        #expect(model.greeting(ghost).text == ghost.greeting.id)
        #expect(ghost.moods.id.contains(model.status(ghost)))
        #expect(defaults.data(forKey: "ghostgame:v1") == progress)
    }

    @Test func whispersAreReadAndOnlyHttpsLinksAreKept() throws {
        func whisper(_ link: String) throws -> Whisper { try JSONDecoder().decode(Whisper.self, from: Data(#"{"n":5,"ghost":"1","t":9,"comments":1,"loves":2,"text":{"en":"Hi","id":null},"link":\#(link)}"#.utf8)) }
        let plain = try whisper("null")
        #expect(plain.text[.id] == "Hi" && plain.link == nil)
        #expect(try whisper(#"{"url":"javascript:alert(1)"}"#).link == nil)
        let reel = try #require(try whisper(#"{"url":"https://www.instagram.com/reels/AbC_12345/?igsh=x","title":null,"thumb":"http://a/b.jpg"}"#).link)
        #expect(reel.target?.absoluteString == "https://www.instagram.com/reel/AbC_12345/")
        #expect(reel.thumb == nil && reel.from == "www.instagram.com" && reel.isVideo)
        #expect(shareAddress(plain, "pocomon", .en).absoluteString == "https://omonomon.securhat.com/whispers/pocomon/?n=5&lang=en")
        #expect(try JSONDecoder().decode(Whisper.self, from: JSONEncoder().encode(plain)) == plain)
    }
}
