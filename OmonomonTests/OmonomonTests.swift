import Foundation
import Testing
import UIKit

@testable import Omonomon

private let content = Content.load()
private let day = Day(DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 12, day: 25).date!)

struct RulesTests {
    @Test func copiedTextsAreComplete() {
        #expect(content.ghosts.map(\.name) == ["Pocomon", "Ngesomon", "Sundemon", "Kuntimon"])
        for lang in Lang.allCases {
            let t = content.texts(lang)
            #expect(t.lang == lang)
            for badge in Badge.all { #expect(!t.badge(badge.id).how.isEmpty) }
            for item in Item.all where item.price != nil { #expect(t.item(item.id) != nil) }
            for level in 1...10 { #expect(!t.title(level).isEmpty) }
            #expect(content.privacy[lang.rawValue]?.isEmpty == false)
        }
        #expect(content.texts(.en).count("newWhispers", 1) == "1 new whisper")
        #expect(content.texts(.en)("chatWith", ["name": "Pocomon"]) == "Chat with Pocomon")
        for ghost in content.ghosts { for kind in ["face", "head", "stage"] { #expect(Bundle.main.url(forResource: "\(kind)-\(ghost.id)", withExtension: "webp") != nil) } }
        #expect(UIFont(name: "ComicNeue-Bold", size: 12) != nil)
    }

    @Test func levelsStartWhereTheWebsitesDo() {
        #expect([0, 49, 50, 1169, 1170, 5000].map(Levels.of) == [1, 1, 2, 9, 10, 10])
        #expect(Levels.part(25) == 0.5)
        #expect(Levels.part(5000) == 1)
    }

    @Test func messagesGiveXpUpToTheDailyLimitAndFinishQuests() {
        var s = Standing()
        var done: [String] = []
        for _ in 0..<15 { done += s.chatted("1", day, content.ghosts).quests.map(\.id) }
        #expect(s.bond["1"] == 20)
        #expect(s.daily.messages == 15)
        #expect(!done.isEmpty && Set(done).count == done.count)
        #expect(s.streak.count == 1)
        _ = s.chatted("1", day.plus(1), content.ghosts)
        #expect(s.bond["1"] == 22)
    }

    @Test func everyDayHasTwoQuestsThatChattingCanFinish() {
        #expect(day.number == 20812) // like Math.floor(Date.UTC(2026, 11, 25) / 86400000) on the website
        #expect(day.text == "2026-12-25")
        for n in 0..<60 {
            let date = day.plus(n)
            let quests = Quest.of(date, content.ghosts)
            var s = Standing()
            for ghost in content.ghosts { for _ in 0..<11 { _ = s.chatted(ghost.id, date, content.ghosts) } }
            #expect(quests.count == 2 && s.daily.done.contains("all"))
            #expect(s.candles == quests.map(\.reward).reduce(0, +) + Quest.allDoneBonus)
        }
    }

    @Test func streakGoesOnOnlyFromOneDayToTheNext() {
        var s = Standing()
        func play(_ date: Day) { for ghost in content.ghosts { for _ in 0..<6 { _ = s.chatted(ghost.id, date, content.ghosts) } } }
        play(day)
        play(day.plus(1))
        #expect(s.streak.count == 2)
        #expect([1, 2, 3].map { s.streak(on: day.plus($0)) } == [2, 2, 0])
        play(day.plus(5))
        #expect(s.streak.count == 1 && s.bestStreak == 2)
    }

    @Test func shopTakesCandlesOnceAndDressesTheBuyer() {
        let gold = Item.all.first { $0.id == "frame-gold" }!
        var s = Standing(candles: 99)
        let tooPoor = s.buy(gold)
        s.candles = 120
        let bought = s.buy(gold)
        #expect(!tooPoor && bought)
        #expect(s.balance == 20 && s.worn(.frame) == "frame-gold")
        let again = s.buy(gold)
        #expect(!again && s.balance == 20)
        s.wear(.stage, "stage-grid") // not owned
        #expect(s.worn(.stage) == nil)
        s.wear(.frame, nil)
        #expect(s.worn(.frame) == nil)
    }

    @Test func highBondBringsHerRibbonAndBadges() {
        var s = Standing(bond: ["2": 769])
        let news = s.chatted("2", day, content.ghosts)
        #expect(news.level == 8)
        #expect(s.owned.contains("frame-ribbon-2") && s.badges.contains("bond-5"))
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
        var s = Standing(candles: 7, owned: ["furn-bed"], bond: ["3": 12])
        _ = s.chatted("3", day, content.ghosts)
        store.standing = s
        #expect(store.standing == s)
        #expect(store.nickname == store.nickname && store.device == store.device && store.device.count == 32)
        #expect(store.firstSeen("1") == store.firstSeen("1"))
        store.mine = [4, 9]
        #expect(store.mine == [4, 9])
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
