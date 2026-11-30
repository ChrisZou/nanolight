<p align="center"><img src="src/icon-256.png" alt="Nanolight's icon" width="96" height="96"></p>

<h1 align="center">Nanolight</h1>
<p align="center"><b>A ⌘Space launcher for the Mac, drawn by <a href="https://github.com/justrach/nanoui">nanoui</a>.</b><br>
Apps, math, files, images, clipboard history and Ask Codex: one keystroke away. Native Zig, no Electron.<br>
<sub>A Mac-only fork of <a href="https://github.com/justrach/nanolight">justrach/nanolight</a>.</sub></p>

<p align="center"><a href="https://github.com/justrach/nanolight/raw/refs/heads/main/docs/promo.mp4"><img src="docs/promo-preview.gif" alt="Introducing Nanolight 2.0, now on Mac, Windows and Linux, in 40 seconds: a MacBook Air and a Dell XPS 13 side by side, then Settings, a Raycast extension and a script command on a MacBook Air, then Windows and Linux on a Dell XPS 13" width="760"></a><br><sub><a href="https://github.com/justrach/nanolight/raw/refs/heads/main/docs/promo.mp4"><b>Watch it with sound →</b></a> · <a href="docs/promo.md">How it was made</a></sub></p>

<p align="center"><img src="docs/images/nanolight.jpg" alt="Nanolight's panel has found Safari from &quot;saf&quot;" width="760"></p>

## What it does

- **Finds apps as you type**: whole names, starts of words, initials (`ss` is System Settings), letters in order, and typos (`chorme` is Chrome). What you open often climbs.
- **Completes inline**: the rest of the top app's name is drawn faintly after the caret. Tab or → takes it; Return never does.
- **Does math**: `2^10 * 3` answers 3,072 (and `0xC00`). Return copies it.
- **Images via Picemon**: type `img ` or `pic ` plus a keyword. Picemon has no public CLI/URL scheme yet, so Nanolight queries its local SQLite index (`~/Library/Application Support/Picemon/picemon.db`) for OCR / description / tags / path. Return opens the file.
- **Files via FSearch**: type `f `, `find `, or `file ` plus a name. Uses the installed [`fsearch`](https://github.com/noahdunnagan/fsearch) CLI/daemon (`~/.local/bin/fsearch`); Return opens the path.
- **Ask Codex**: On macOS, Return on Ask Codex opens the prompt in an interactive Codex session in a new Warp terminal tab; ⌘↩ shows the answer in the launcher instead. Paste (⌘V) or drop images onto the panel to send them along; Backspace in an empty field removes the last one.
- **Web search**: press ⇧↩ in the main field to search Google for the text you typed in your default browser.
- **Warp agent**: type `wp ` plus a task and press Return in Nanolight to send it in a new native Warp Agent conversation. Nanolight uses Warp Scripting when installed and otherwise opens the standard Warp app. Uses Warp's selected model and `~/code/ai/warp`. Allow Nanolight in macOS **Privacy & Security → Accessibility** for automatic paste; Warp Scripting is not required. The task remains on the clipboard. Typing, clicking, copying other content, or reopening Nanolight before submission cancels the handoff and preserves the task for retry.
- **⌘1–⌘9** run a row at once; ↑ ↓ and ⌃N ⌃P move.
- Lives in the menu bar: no Dock icon, and nothing drawn while it's idle.
- **Restart or quit from the panel**: type `reload` / `restart` / `re`…, Chinese `重启` / `重载`, or `quit` / `退出` / `关掉`, then Return.
- **Message a webhook**: type `pm ` (or `PM `) plus a note, then Return. Nanolight POSTs `{"text": …}` with a Bearer key, in the background, and a notification says whether it went. The URL and key live in `~/Library/Application Support/Nanolight/pm-webhook.json` (`{"url": "https://…", "key": "…"}`), never in the repo.
- **Raycast extensions**: extensions from the [Raycast Store's repository](https://github.com/raycast/extensions) (MIT) run in the panel: their lists, details and forms, their actions on ⌘K. Choose **Install Raycast Extension…** to search the store. They are React and TypeScript, so they need [Node.js](https://nodejs.org) 20 or later on your computer; Nanolight brings none, and runs them through its own version of `@raycast/api` ([raycast/README.md](raycast/README.md)). AI, OAuth and the menu bar aren't supported.
- **Raycast script commands** ([raycast/script-commands](https://github.com/raycast/script-commands), MIT): any script with `@raycast.*` comments, dropped in the Script Commands folder, is a row. Nanolight runs it itself, no Node needed: its arguments as a form, its output as it prints (`fullOutput`), its last line (`compact`), or nothing (`silent`).
- **Settings in the panel**: ⌘,, the gear in the footer, or type "settings". **Show in Menu Bar** hides the menu bar icon; Settings stays a ⌘, away.

## Sync across Macs (optional)

Off until you turn it on: choose **Sign In with Codegraff** in Settings or the menu bar icon's menu. Your browser opens codegraff.com to approve the sign-in, and from then on every Mac signed in to the same account shares:

- the key that opens Nanolight,
- whether Google suggestions are on,
- how often you open each app, so an empty panel suggests the same apps everywhere.

Two Macs merge rather than overwrite: the key and the suggestions setting follow whichever Mac changed them last, and each app keeps its higher count. Nothing else is sent: no queries, no history, no files. The sign-in key is kept in your Keychain, and **Sign Out of Codegraff** revokes it.

Syncing goes through your Codegraff account, so [Codegraff's terms](https://codegraff.com/terms) and [privacy policy](https://codegraff.com/privacy) apply to it. New accounts made by signing in from Nanolight get $2 of Codegraff credit.

## Clipboard history (optional)

Open with **⌘⇧V**, press **⌘⇧C** in the open launcher, or type **clip** or **cb** there and press Return. Choose **Enable Clipboard History** to start recording on this Mac. Type to filter, Return to paste into the previous app, **⌥⌫** to delete, and **⌘P** to pin or unpin. **Clear Clipboard History** is in the menu bar menu and clears pins too; the current system clipboard stays intact. If ⌘⇧V is already registered by another app, use ⌘⇧C, `clip` / `cb` or the menu instead.

Return puts the item back on the clipboard. Auto-paste asks for Accessibility the first time: in **System Settings → Privacy & Security → Accessibility**, enable **Nanolight**, then paste again. Capture and browsing do not need that permission. Text, PNG/TIFF images and individual file URLs retain their original clipboard representation; multi-file copies appear as separate items.

History stays local, outside Codegraff sync, with limits of 200 items, 7 days and 32 MiB (including pins). Turning capture off keeps saved history and ignores copies made while disabled.

## Install

Build it (below) and copy `zig-out/Nanolight.app` to Applications. macOS 14 or later, Apple silicon. Signed releases of this fork, if any are published, update themselves from [this fork's releases](https://github.com/ChrisZou/nanolight/releases), never upstream's.

On first run a short welcome picks the key that opens it (⌘Space, ⌥Space, ⌃Space or ⌥⌘Space; any other can be recorded later in Settings) and says who else holds it. Spotlight gives up ⌘Space in System Settings → Keyboard → Keyboard Shortcuts → Spotlight.

## Build

You need Zig 0.17.0 and Xcode or the Command Line Tools.

```sh
zig build test      # search, math, suggestions and the panel, through nanoui's Tester
zig build run       # build and open it
zig build app       # zig-out/Nanolight.app, for /Applications
zig build app -Dbuild=4   # the build number the footer shows; bump it each time you ship
VERSION=0.1.0 sh macos/package.sh   # the release: signed app, disk image, update zip, manifest.json
cd raycast && npm test              # the Raycast extensions' host
```

`macos/package.sh` signs with `$CODESIGN_IDENTITY` and notarizes when notary credentials are set (see the script); otherwise it signs ad hoc. Pushing a `v*` tag runs `.github/workflows/release.yml`, which builds, signs and attaches the release.

## How it's made

| File | What |
| --- | --- |
| `src/main.zig` | The app: the window, the hot key, the menu bar icon, updates |
| `src/view.zig` | The panel: query, rows, footer, keys |
| `src/results.zig` | What a query lists, in order |
| `src/search.zig` | Fuzzy matching and ranking, allocation-free |
| `src/calc.zig` | The calculator |
| `src/suggest.zig` | Google's completions: the privacy guard, decoding, the cache (after [browse](https://github.com/justrach/browse)) |
| `src/pic.zig` | Picemon image search over its SQLite index |
| `src/file.zig` | FSearch whole-disk file search (`f ` / `find ` / `file `) |
| `src/ai.zig` | One-shot Codex Q&A (`ai ` / `ask `) |
| `src/pm.zig` | Project-manager webhook (`pm ` / `PM `) |
| `src/lookup.zig` | Runs the Picemon and FSearch searches off the main thread |
| `src/clipboard*.zig` | Clipboard history: capture, store, panel, paste |
| `src/preview.zig` | The results page in the panel (WKWebView) |
| `src/panel_mac.zig`, `src/panel_pc.zig` | The panel's window on the Mac, and on Windows and Linux |
| `src/hotkey*.zig`, `src/apps_*.zig`, `src/single*.zig`, `src/login.zig`, `src/keychain*.zig` | Each platform's key, apps, single copy, login item and secret |
| `src/raycast*.zig`, `raycast/` | Raycast extensions: the panel's screen, the Node host and its `@raycast/api` |
| `src/script_commands.zig`, `src/script_run.zig` | Raycast script commands, run in Zig |
| `src/onboard.zig`, `src/shortcut.zig`, `src/recorder.zig` | The welcome, which key is free, recording one's own |
| `src/film.zig`, `src/stage.zig`, `tools/film.sh` | The walkthrough, rendered offscreen |
| `src/promo.zig`, `src/promo_scene.zig`, `src/promo_camera.zig`, `tools/promo.sh`, `tools/promo/` | The promo: nanoui's shots, Blender's laptops, the Windows and Linux recordings ([docs/promo.md](docs/promo.md)) |

The icon is drawn by `tools/icon.py`. `src/backdrop.jpg` (the film's cover art) was made with OpenAI's image model.

## License

MIT
