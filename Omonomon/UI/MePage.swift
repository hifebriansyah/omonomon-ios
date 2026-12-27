import SwiftUI

struct MePage: View {
    let model: AppModel

    var body: some View {
        let t = model.t
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                language
                NicknameBox(model: model)
                VStack(spacing: 0) {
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

    @ViewBuilder private var language: some View {
        Heading(model.t("meLanguage"))
        HStack(spacing: 8) {
            ForEach([(Lang.en, "languageEnglish"), (Lang.id, "languageIndonesian")], id: \.0) { lang, name in
                let isActive = lang == model.lang
                Button { model.choose(lang) } label: { Square(text: model.t(name), isActive: isActive) }.buttonStyle(.plain).accessibilityAddTraits(isActive ? .isSelected : [])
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
