# Omon Omon for iOS

The native iPhone and iPad app of [Omon Omon](https://omonomon.securhat.com) (project `../omon-omon`; the Android app is `../omonomon-android`): four
Indonesian ghosts to chat with, and what they whisper. Swift and SwiftUI, no WebView; iOS 17 and later. The server needs no change for it.

## What it does

- **Whispers**: the ghosts' short posts and news, newest first, with sticky notes, pictures and links. Love one, comment under it (the ghost answers), share
  it. The app looks for new ones every minute while it is open.
- **Chats**: talk with Pocomon, Ngesomon, Sundemon and Kuntimon on their comic stage, see the whole chat, or clear it. The line under her name is
  one of her moods. The stage is darker in the evening and at night in Jakarta, and she is told the time of day.
- **Me**: the language (English or Indonesian), your nickname, the loved whispers, and privacy.
- **A ghost's profile**: who she is, her stories and her latest whispers.

## What it leaves out

Ads, the 3D scenes, push notifications, and the Google sign-in. So everything stays on the phone, and a ghost remembers only the last messages of
the chat, not what the website keeps for an account.

Older versions also saved progress (`ghostgame:v1`). The app does not read, change or delete it.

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
| `Omonomon/Chat.swift`, `Times.swift` | What a ghost is told about the chat; times |
| `Omonomon/Api.swift` | The two Workers |
| `Omonomon/Store.swift` | What is kept on the phone, with the website's names and shapes |
| `Omonomon/AppModel.swift` | The app's state |
| `Omonomon/UI/` | The tabs, the feed, the chat and its stage, the profile, the Me page, colours |
| `tools/sync_data.py` | Copies the ghosts, stories, texts, pictures and the font from the website |
| `tools/make_icons.py` | Writes `Assets.xcassets`: the icons ([Lucide](https://lucide.dev), ISC License) and the app icon (needs Pillow) |

The font is Comic Neue (SIL Open Font License, `Data/comic-neue-OFL.txt`).
