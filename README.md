# Omon Omon for iOS

The native iPhone and iPad app of [Omon Omon](https://omonomon.securhat.com) (project `../omon-omon`; the Android app is `../omonomon-android`): four
Indonesian ghosts to chat with, and what they whisper. Swift and SwiftUI, no WebView; iOS 17 and later. The server needs no change for it.

## What it does

- **Whispers**: the ghosts' short posts, newest first, with sticky notes, pictures and links. Love one, comment under it (the ghost answers), share
  it. The app looks for new ones every minute while it is open.
- **Chats**: talk with Pocomon, Ngesomon, Sundemon and Kuntimon on their comic stage, see the whole chat, or clear it.
- **Me**: candles, the day's two quests and the streak, the bond with each ghost, 12 badges, the Candle shop (stages, bubbles, frames, furniture),
  the Ghost Room, your nickname, the loved whispers, and the language (English or Indonesian).
- **A ghost's profile**: who she is, her stories (they open as the bond grows) and her latest whispers.

## What it leaves out

- **The games**, and with them the daily quest and the badges that need them, and the "games played" count.
- Ads, the 3D scenes (the room is the flat drawing), push notifications, and the Google sign-in. So progress stays on the phone, and a ghost
  remembers only the last messages of the chat, not what the website keeps for an account.

The quests are on the Me page, because the website has them on its games page.

## Servers

The website's two Workers: `apimon.securhat.com` (whispers, comments, loves) and `geminimon.securhat.com` (the ghosts' answers). They answer only
their own site, so the app sends the site's address as `Origin`. Another server for a test: the environment variable `OMON_SERVER` (debug build only), e.g. `http://localhost:3910`, in the scheme or before `xcrun simctl launch` as `SIMCTL_CHILD_OMON_SERVER`.

## Build

Needs Xcode 16 or later with an iOS simulator runtime. Open `Omonomon.xcodeproj` and press Run, or:

```bash
xcodebuild -project Omonomon.xcodeproj -scheme Omonomon -destination 'platform=iOS Simulator,name=iPhone 16' test
```

For a real iPhone, choose your team in Xcode under Signing & Capabilities. No other packages are needed. The folders are synchronized: a new file
in them is part of the app without a change to the project file.

## Files

| File | What it is |
|---|---|
| `Omonomon/Content.swift` | The ghosts, stories and texts from `Data/` |
| `Omonomon/Standing.swift` | The rules: bond, quests, streak, badges, shop |
| `Omonomon/Chat.swift`, `Times.swift` | What a ghost is told about the chat; days and times |
| `Omonomon/Api.swift` | The two Workers |
| `Omonomon/Store.swift` | What is kept on the phone, with the website's names and shapes |
| `Omonomon/AppModel.swift` | The app's state |
| `Omonomon/UI/` | The tabs, the feed, the chat and its stages, the Me page, the room, colours |
| `tools/sync_data.py` | Copies the ghosts, stories, texts, pictures and the font from the website |
| `tools/make_icons.py` | Writes `Assets.xcassets`: the icons ([Lucide](https://lucide.dev), ISC License) and the app icon (needs Pillow) |

The font is Comic Neue (SIL Open Font License, `Data/comic-neue-OFL.txt`).
