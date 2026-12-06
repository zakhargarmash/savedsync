# SavedSync

![SavedSync — Telegram Saved Messages, synced with a folder on your PC](docs/banner.png)

**Your Telegram Saved Messages, synced with a folder on your Windows PC.**

Send photos and files to yourself in Telegram from your phone — they show up in a folder on your computer. Drop a file into another folder — it shows up in Telegram on your phone. Over Wi-Fi or mobile data, no cables, no cloud drive, no phone app to install.

> Status: **in test.** Star the repo to follow along.

## Why

Phone-to-PC file transfer is still annoying. Phone Link says it's connected when it isn't. LocalSend needs both devices on the same Wi-Fi. Cloud drives want another account. But everyone already has Telegram on both devices — and Saved Messages is the place we already send things to ourselves.

SavedSync turns that habit into a sync.

## Features (v1)

- **From phone → PC.** Every file you send to Saved Messages is downloaded into a folder of your choice, original quality (send photos *as files* to skip compression). Up to 2 GB per file (4 GB with Premium) — no bot, no 20 MB Bot API limit.
- **From PC → phone.** Drop a file into the *To phone* folder and it appears in your Saved Messages.
- **Keep Saved Messages clean.** Optionally delete files from Telegram after they're downloaded. Texts and links are never touched.
- **Works while you're away.** If the PC is off, files wait in Telegram and download as soon as it's back.
- **Sign in with a QR code**, like Telegram Desktop. Phone number + code also works, 2FA supported.
- **Lives in the tray**, starts with Windows.

## How it works

- Built with **Flutter for Windows**.
- Talks to Telegram through **[TDLib](https://github.com/tdlib/td)**, Telegram's official client library, via FFI (`tdjson`).
- Saved Messages is your own chat (`chat_id == your user id`). SavedSync listens for `updateNewMessage`, calls `downloadFile` for photos, videos and documents, moves the result into your folder and (optionally) `deleteMessages`.
- A file-system watcher on the *To phone* folder sends new files with `sendMessage` + `inputMessageDocument`.
- Your session stays on your PC, in TDLib's encrypted local database. SavedSync has no server, no analytics and no telemetry.

## Privacy

SavedSync only reads and writes your **Saved Messages**. It never opens other chats, never sends anything anywhere except Telegram, and the full source is right here.

## Roadmap

- [ ] v1: download, delete-after-download, *To phone* folder, tray, autostart
- [ ] Folders by type (photos / videos / documents)
- [ ] Download limits (max file size, metered connections)
- [ ] macOS and Linux

## Building from source

You need Windows 10/11, [Flutter](https://docs.flutter.dev/get-started/install/windows/desktop) with the Windows desktop toolchain (Visual Studio 2022 with *Desktop development with C++*) and Git.

1. **Get your own Telegram API keys** at [my.telegram.org](https://my.telegram.org) → *API development tools*. Copy `telegram.example.json` to `telegram.json` and put them there. `telegram.json` is git-ignored — never commit it.
2. **Get TDLib** (builds it with [vcpkg](https://github.com/microsoft/vcpkg); the first time takes 20–60 minutes):
   ```powershell
   powershell -ExecutionPolicy Bypass -File tool\setup.ps1
   ```
3. **Run or build:**
   ```powershell
   flutter run -d windows --dart-define-from-file=telegram.json
   flutter build windows --release --dart-define-from-file=telegram.json
   ```
   The app ends up in `build\windows\x64\runner\Release\` together with `tdjson.dll`.

CI (`ci/build.yml`, copy it to `.github/workflows/` to enable) does the same on every push and attaches a zip to GitHub Releases for `v*` tags. Add `TG_API_ID` and `TG_API_HASH` as repository secrets.

## Project layout

```
lib/
  td/td_json.dart       FFI binding to tdjson.dll, receive loop in its own isolate
  td/td_client.dart     request/response + update stream on top of it
  core/engine.dart      sign-in, Saved Messages → folder, folder → Saved Messages
  core/settings.dart    everything remembered between runs
  ui/                   screens from the design concept
  i18n.dart             English + Russian
tool/setup.ps1          fetches TDLib
windows/                Flutter runner (single instance, starts hidden with --hidden)
```

## License

MIT © [Zakhar Garmash](https://github.com/zakhargarmash)
