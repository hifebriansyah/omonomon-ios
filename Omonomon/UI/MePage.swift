import SwiftUI

struct MePage: View {
    let model: AppModel

    var body: some View {
        let t = model.t
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    tile("\(model.standing.balance)", t("meCandles"))
                    tile("\(model.standing.bestStreak) \(t("meDays"))", t("meStreak"))
                }
                quests
                language
                NicknameBox(model: model)
                bonds
                Shop(model: model)
                badges
                VStack(spacing: 0) {
                    door(t("meRoom"), .room)
                    door(t("meLoved"), .loved, count: model.loved.count)
                    door(t("mePrivacy"), .privacy)
                }
                .padding(.top, 10)
            }
            .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 24).frame(maxWidth: pageWidth).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .page(t("meTitle"))
    }

    private func tile(_ value: String, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.title2.bold()).foregroundStyle(Color.words)
            Text(verbatim: name).font(.footnote).foregroundStyle(Color.muted)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.panel, in: .rect(cornerRadius: 12)).accessibilityElement(children: .combine)
    }

    /// Today's quests. On the website they are on the games page.
    @ViewBuilder private var quests: some View {
        let t = model.t
        let daily = model.standing.daily
        let streak = model.standing.streak(on: Day())
        Heading(t("questsTitle"))
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Icon("flame", size: 16)
                Text(verbatim: streak > 0 ? t.count("streakDays", streak) : t("streakNone")).font(.footnote)
            }
            .foregroundStyle(Color.candle)
            ForEach(model.quests) { quest in
                let have = daily.done.contains(quest.id) ? quest.target : min(quest.have(daily), quest.target)
                let isDone = have >= quest.target
                VStack(spacing: 5) {
                    HStack(spacing: 8) {
                        Text(verbatim: quest.text[model.lang]).font(.subheadline).foregroundStyle(isDone ? Color.good : .words)
                        Spacer(minLength: 0)
                        Text(verbatim: "\(have)/\(quest.target)").font(.footnote).foregroundStyle(Color.muted)
                        Text(verbatim: "+\(quest.reward)").font(.footnote.bold()).foregroundStyle(Color.candle)
                    }
                    Bar(part: Double(have) / Double(quest.target), color: isDone ? .good : .brand, height: 4)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.panel, in: .rect(cornerRadius: 12))
    }

    @ViewBuilder private var language: some View {
        Heading(model.t("meLanguage"))
        HStack(spacing: 8) {
            ForEach([(Lang.en, "languageEnglish"), (Lang.id, "languageIndonesian")], id: \.0) { lang, name in
                let isActive = lang == model.lang
                Button { model.choose(lang) } label: { Square(text: model.t(name), isActive: isActive) }.buttonStyle(.plain).accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var bonds: some View {
        Heading(model.t("meBonds"))
        ForEach(model.content.ghosts) { ghost in
            let level = model.standing.level(ghost.id)
            NavigationLink(value: Route.profile(ghost)) {
                HStack(spacing: 10) {
                    Face(ghost: ghost, size: 36)
                    VStack(alignment: .leading, spacing: 5) {
                        (Text(verbatim: ghost.name).foregroundStyle(Color.words) + Text(verbatim: " · \(level) · \(model.t.title(level))").font(.footnote).foregroundStyle(Color.muted)).lineLimit(1)
                        Bar(part: Levels.part(model.standing.bond[ghost.id] ?? 0), color: ghost.color, height: 4)
                    }
                }
                .padding(.vertical, 3).contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var badges: some View {
        Heading(model.t("meBadges"))
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8, alignment: .top)], spacing: 8) {
            ForEach(Badge.all, id: \.id) { badge in
                let words = model.t.badge(badge.id)
                let isEarned = model.standing.badges.contains(badge.id)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: words.name).font(.subheadline.bold()).foregroundStyle(Color.words)
                    Text(verbatim: words.how).font(.caption).foregroundStyle(Color.muted)
                }
                .padding(10).frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading).background(Color.panel, in: .rect(cornerRadius: 12))
                .overlay { if isEarned { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.candle) } }.opacity(isEarned ? 1 : 0.5).accessibilityElement(children: .combine).accessibilityAddTraits(isEarned ? .isSelected : [])
            }
        }
    }

    private func door(_ name: String, _ route: Route, count: Int = 0) -> some View {
        NavigationLink(value: route) {
            (Text(verbatim: name).foregroundStyle(Color.words) + Text(verbatim: count > 0 ? " · \(count)" : "").foregroundStyle(Color.muted))
                .padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).overlay(alignment: .bottom) { Color.line.frame(height: 1) }.contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

private struct Square: View {
    let text: String
    var isActive = false

    var body: some View {
        Text(verbatim: text).font(.footnote).foregroundStyle(Color.words).lineLimit(1).padding(.horizontal, 14).frame(minHeight: 44)
            .background(isActive ? Color.brand.opacity(0.22) : .clear, in: .rect(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(isActive ? Color.brand : Color(hex: 0x4A4F5C)) }.contentShape(.rect)
    }
}

private struct NicknameBox: View {
    let model: AppModel
    @State private var text: String
    @State private var note = "meNickNote"
    @FocusState private var focused: Bool

    init(model: AppModel) {
        self.model = model
        _text = State(initialValue: model.nickname)
    }

    var body: some View {
        let t = model.t
        Heading(t("meNickname"))
        HStack(spacing: 8) {
            TextField("", text: $text).font(.subheadline).foregroundStyle(Color.words).autocorrectionDisabled().submitLabel(.done).focused($focused).onSubmit(save).accessibilityLabel(t("meNickname"))
                .padding(.horizontal, 12).frame(minHeight: 44).background(Color.panel, in: .rect(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.edge) }
                .onChange(of: text) {
                    if text.count > 24 { text = String(text.prefix(24)) }
                    if text != model.nickname { note = "meNickNote" }
                }
            Button(action: save) { Square(text: t("meSave")) }
            Button {
                text = Nickname.random()
                save()
            } label: { Square(text: t("meRandom")) }
        }
        .buttonStyle(.plain)
        Text(verbatim: t(note)).font(.footnote).foregroundStyle(note == "meNickBad" ? Color(hex: 0xFF8A80) : .muted)
    }

    private func save() {
        if model.rename(text) {
            text = model.nickname
            note = "meNickSaved"
            focused = false
        } else {
            note = "meNickBad"
        }
    }
}

// MARK: - The Candle shop

private struct Shop: View {
    let model: AppModel
    @State private var message = ""

    var body: some View {
        let t = model.t
        Heading(t("shopTitle"))
        Text(verbatim: t("shopBalance", ["n": model.standing.balance])).font(.subheadline).foregroundStyle(Color.candle)
        if !message.isEmpty { Text(verbatim: t(message)).font(.footnote).foregroundStyle(message == "shopPoor" ? Color.bad : .good) }
        ForEach(Kind.allCases, id: \.self) { kind in
            Text(verbatim: t(kind.title)).font(.footnote.bold()).foregroundStyle(Color.muted).padding(.top, 8)
            if kind != .room {
                let isNone = model.standing.worn(kind) == nil
                row(t("shopDefault"), t(isNone ? "shopWorn" : "shopWear"), isOff: isNone) { wear(kind, nil) }
            }
            ForEach(Item.all.filter { $0.kind == kind && ($0.price != nil || model.standing.owned.contains($0.id)) }) { item($0) }
        }
        Text(verbatim: t("shopGhostStage")).font(.footnote).foregroundStyle(Color.muted).padding(.top, 4)
    }

    @ViewBuilder private func item(_ item: Item) -> some View {
        let t = model.t
        let name = t.item(item.id) ?? t("shopRibbon", ["n": model.content.ghost(String(item.id.suffix(1)))?.name ?? ""])
        if !model.standing.owned.contains(item.id) {
            let price = item.price ?? 0
            row(name, t("shopBuy", ["n": price]), isFaint: model.standing.balance < price) {
                // furniture is not worn: its row says that it is owned
                message = model.buy(item) ? (item.kind == .room ? "" : "shopBought") : "shopPoor"
            }
        } else if item.kind == .room {
            row(name, t("shopOwned"), isOff: true) {}
        } else {
            let isWorn = model.standing.worn(item.kind) == item.id
            row(name, t(isWorn ? "shopWorn" : "shopWear"), isOff: isWorn) { wear(item.kind, item.id) }
        }
    }

    private func wear(_ kind: Kind, _ id: String?) {
        model.wear(kind, id)
        message = ""
    }

    private func row(_ name: String, _ action: String, isOff: Bool = false, isFaint: Bool = false, _ act: @escaping () -> Void) -> some View {
        HStack {
            Text(verbatim: name).font(.subheadline).foregroundStyle(Color.words)
            Spacer()
            Button(action: act) { Outlined(text: action, isFaint: isOff || isFaint) }.buttonStyle(.plain).disabled(isOff).accessibilityLabel("\(name): \(action)")
        }
    }
}
