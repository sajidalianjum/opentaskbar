# OpenTaskbar

A lightweight, macOS menubar utility that replaces the Dock with a customizable, Windows-style taskbar. It shows grouped app buttons by default, with optional individual window buttons, hover previews, a Spotlight-triggering Start button, drag-to-reorder apps, and per-app context menus.

> **Status:** OpenTaskbar ships as a prebuilt release and is tested in CI (110+ tests). The prebuilt app is **ad-hoc signed** (no Apple Developer ID); use the [one-line `curl` installer](#from-a-release) to skip the Gatekeeper prompt, or unblock the first launch manually.

[![CI](https://github.com/sajidalianjum/opentaskbar/actions/workflows/ci.yml/badge.svg)](https://github.com/sajidalianjum/opentaskbar/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/sajidalianjum/opentaskbar)](https://github.com/sajidalianjum/opentaskbar/releases)
[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg)](LICENSE)

## Demo

[![OpenTaskbar demo](media/opentaskbar-thumbnail.png)](https://www.youtube.com/watch?v=mGSwh38_Lhs)

## Features

- **Windows-style taskbar** — grouped app buttons by default, or optional individual window buttons with titles
- **Hover previews** — hover an app or window for thumbnails or a window list
- **Start button** — a Spotlight button at the left edge of the bar; clicking it opens Spotlight
- **Drag-to-reorder** — drag apps to rearrange them; pinned apps keep their own order
- **Pin/unpin** — pinned apps stay on the taskbar even when not running
- **Window activation** — cycle app windows or activate individual windows in the opt-in mode
- **Rich context menus** — per-window activate/close, Close All, Quit / Force Quit / Quit Apps to the Right, "Don't Quit When Closed" protection, and Finder extras (New Window, Open folder, Empty Trash)
- **Fullscreen handling** — the taskbar hides automatically while a fullscreen or player window is active (configurable) and can be revealed from the bottom edge on fullscreen Spaces
- **Multi-screen support** — one taskbar per display (configurable)
- **Two styles** — a full-width *Taskbar* or a floating *Dock*-style pill
- **Themes** — system / dark / light / custom background color, with automatic translucency (vibrancy)
- **Window overlap handling** — optionally keep windows above the taskbar
- **Launch animation** — apps animate in when they launch; minimize/restore bounce animations
- **Crash safety** — the Dock is saved before it's hidden and restored on unexpected exits
- **Built-in updates** — checks GitHub releases daily and installs + relaunches in place (checksum- and signature-verified, no re-downloading)
- **Zero dependencies** — pure AppKit + Apple SDKs, Swift Package Manager only

## Requirements

- **macOS 14.0 (Sonoma) or later** — Intel or Apple Silicon
- **Accessibility permission (required)** — needed to switch, focus, minimize, and close windows. OpenTaskbar cannot function without it.
- **Screen Recording permission (optional)** — only needed for live hover thumbnails. If capture is unavailable, hover falls back to the window list.

## Localization

OpenTaskbar uses the native macOS bundle localization system. All static UI text goes through `L10n`, and macOS chooses the best matching locale from the user's preferred languages (including a per-app language override) when the app launches. English is the development-language fallback. Bundled locales currently include English, Spanish, French, German, Italian, Brazilian Portuguese, Simplified Chinese, Japanese, Korean, Hindi, Arabic, and Urdu.

To add a translation, create `Resources/<locale>.lproj/` and add:

- `Localizable.strings` with the keys from `Resources/en.lproj/Localizable.strings`
- `Localizable.stringsdict` for pluralized strings, using the English file as the structural template
- `InfoPlist.strings` for localized Accessibility, Screen Recording, and Automation permission prompts

`Scripts/build.sh` copies every `*.lproj` directory into `OpenTaskbar.app/Contents/Resources`, which is required because the app bundle is assembled manually. A language change normally takes effect after relaunching OpenTaskbar. macOS cannot translate arbitrary languages automatically; each supported language needs its own reviewed translation file. App names and window titles supplied by macOS remain untouched.

## Installation

### From a release

**Recommended — one-line install** (no Gatekeeper prompt):

```bash
curl -fsSL https://github.com/sajidalianjum/opentaskbar/releases/latest/download/install.sh | bash
```

Installs the latest release into your Applications folder.

**Or install manually:** download the latest `OpenTaskbar-*.zip` from the [Releases](https://github.com/sajidalianjum/opentaskbar/releases) page, unzip it, and drag `OpenTaskbar.app` into **Applications**. Then allow it once:

- **macOS 15 (Sequoia) and later:** open **System Settings → Privacy & Security** and click **Open Anyway** next to the OpenTaskbar warning.
- **macOS 14 (Sonoma):** **right-click** `OpenTaskbar.app` → **Open** → **Open**.

Grant **Accessibility** permission when prompted (required); **Screen Recording** is optional, for hover thumbnails.

> **Updating:** installed copies update themselves — see [Updating](#updating). Release builds change signature between versions, so you may need to re-grant Accessibility / Screen Recording once after updating; your settings are unaffected.

### Build from source

Requires Xcode Command Line Tools (`xcode-select --install`) or a full Xcode installation — `swift` must be available on your `PATH`.

```bash
git clone https://github.com/sajidalianjum/opentaskbar.git
cd opentaskbar

# Build, package into OpenTaskbar.app, and launch it
./Scripts/run.sh

# Or just build the .app bundle (+ distributable zip) without launching
./Scripts/build.sh
# Output: build/OpenTaskbar.app, build/OpenTaskbar-<version>.zip, build/OpenTaskbar.zip
```

Debug / release builds without the app bundle:

```bash
swift build                 # debug binary
swift build -c release      # release binary
```

> **Note:** `Scripts/build.sh` builds a **universal** (Intel + Apple Silicon) release binary, assembles `OpenTaskbar.app`, embeds the accessibility entitlement, code-signs it, and packages a distributable `build/OpenTaskbar-<version>.zip` (plus a version-less `build/OpenTaskbar.zip` alias used by the installer). It signs with your identity if `OPENTASKBAR_SIGN_IDENTITY` is set (or a local `OpenTaskbarDev` identity), and falls back to ad-hoc signing otherwise. For a one-command release artifact, use `./Scripts/release.sh`.

### First launch & permissions

1. Launch OpenTaskbar. A system dialog asks for **Accessibility** access.
2. Open **System Settings → Privacy & Security → Accessibility** and make sure OpenTaskbar is enabled. The app waits and starts automatically once granted.
3. (Optional) For hover thumbnails, grant **Screen Recording** in **System Settings → Privacy & Security → Screen & System Audio Recording**.
4. The Dock is hidden automatically (it is restored when you quit OpenTaskbar via the menu bar, or automatically if the app crashes).

## Usage

### Mouse interactions

| Action | Result |
|---|---|
| **Click** an app | Activate, cycle, or minimize its windows; in individual mode, activate or minimize the selected window |
| **Hover** an app or window | Thumbnail preview when enabled and available, otherwise a window list where applicable |
| **Hover** a preview thumbnail | Shows a close button on that window's card; click the card to activate that window |
| **Right-click** an app | Context menu: per-window actions, pin/unpin, quit options, Finder shortcuts |
| **Drag** an app | Reorder it on the taskbar |
| **Click the Start button** | Opens Spotlight |

### Context menu

Right-click any app button for:

- A list of the app's windows (with keyboard shortcuts `⌘1`, `⌘2`, …), each clickable to focus, plus **Close All Windows**
- **Pin to taskbar** / **Unpin from taskbar** — pinned apps remain on the bar when not running
- **Don't Quit When Closed** / **Allow Quit When Closed** — prevents the app from being quit when its last window closes
- **Quit** submenu: **Quit** (⌘Q), **Quit Apps to the Right**, **Force Quit**
- Finder-specific items: **New Finder Window**, **Open** (recent folders), **Empty Trash…**

### Menu bar icon

The menubar icon gives you **Check for Updates…**, **About OpenTaskbar**, **Preferences…** (⌘,), and **Restore Dock & Quit** (⌘Q) — the reliable way to get your Dock back. When a newer release exists, the menu grows an **Update to &lt;version&gt; and Relaunch…** item at the top.

### Updating

OpenTaskbar updates itself. It checks the GitHub release feed once a day, and when a new version is published it asks before installing — the download is verified against its published SHA-256 and the app's code signature, then swapped in place and relaunched. Nothing is installed without your say-so unless you turn on *Download and Install Updates Automatically*.

If an update arrives while you have OpenTaskbar open, you can also run the installer again:

```bash
curl -fsSL https://github.com/sajidalianjum/opentaskbar/releases/latest/download/install.sh | bash
```

**Permissions after an update:** because release builds are ad-hoc signed, macOS treats each update as a new binary and the Accessibility grant has to be re-approved once — the app clears the stale entry for you so you get a clean prompt. Signing releases with a stable identity removes this (see [docs/RELEASE.md](docs/RELEASE.md)).

## Settings

Open **Preferences…** from the menu bar (⌘,). Changes apply immediately.

| Section | Setting | Default | Description |
|---|---|---|---|
| General | Style | Taskbar | `Taskbar` (full-width bar) or `Dock` (floating pill) |
| General | Bar Alignment | Center | Left / center / right placement of the bar on screen |
| General | Show on All Screens | On | One taskbar per display vs. primary display only |
| Appearance | Background Theme | System | System / Dark / Light / Custom |
| Appearance | Custom Color | — | Background color (shown when theme is Custom) |
| Appearance | App Icon Size | 32 pt | Icon size, 16–64 pt |
| Appearance | Bar Spacing | 4 px | Spacing between app buttons, 0–16 px |
| Display Options | Launch at Login | On | Start automatically at login |
| Display Options | Enable Animations | On | Launch / minimize / restore animations |
| Display Options | Show Window Thumbnails on Hover | Off | Live thumbnails vs. window list; requires Screen Recording |
| Display Options | Show Windows From All Spaces | Off | Include windows from other desktop Spaces in the taskbar; requires Screen Recording for window titles |
| Display Options | Show App Names | Off | Show app names, or window titles in individual mode |
| Display Options | Show Individual Window Buttons | Off | Show one button per window instead of grouping by app |
| Display Options | Show Spotlight Button | On | Show/hide the Start (Spotlight) button |
| Display Options | Show Apps Button | On | Show/hide the Apps button (macOS Apps launcher) left of the Spotlight button |
| Display Options | Hide Taskbar on Fullscreen | On | Auto-hide when a fullscreen window is active |
| Display Options | Reveal Taskbar at Bottom Edge on Fullscreen | On | With Hide Taskbar on Fullscreen, move the pointer to the bottom edge of a fullscreen Space to reveal the taskbar |
| Display Options | Shrink Dock in Mission Control | On | While running, shrink the Dock to a 1px sliver so it stays out of the way in Mission Control |
| Display Options | Quit Apps When All Windows Close | Off | Quit an app when its last window closes |
| Display Options | Keep Zoomed Windows Above Taskbar | Off | Keep zoomed or tiled windows above the bar |
| Display Options | Keep All Windows Above Taskbar | Off | Resize or move overlapping windows; fullscreen windows are excluded |
| Updates | Automatically Check for Updates | On | Check the release feed once a day |
| Updates | Download and Install Updates Automatically | Off | Install without asking |
| Updates | Include Pre-release Versions | Off | Also consider GitHub pre-releases |
| — | Reset to Defaults | — | Restore all defaults |

## How it works

- **Window tracking** — a 0.5-second poll of the window list plus `NSWorkspace` notifications (launch/terminate/activate) and per-app `AXObserver` callbacks (open/close/minimize/focus) keep the taskbar in sync without continuous AX traffic.
- **Window management** — all focus, minimize, close, and fullscreen operations go through the Accessibility (AX) API.
- **Thumbnails** — live previews are captured asynchronously with ScreenCaptureKit (`SCScreenshotManager`) on macOS 14+, with a `CGWindowList` capture fallback; if capture still fails, the taskbar shows the window list instead.
- **Hiding the Dock** — the Dock's autohide state is saved to `~/.config/opentaskbar/dock-state.plist` before hiding and restored on quit or crash. Enabling **Shrink Dock in Mission Control** also saves the Dock's icon size and sets it to 1 while running, so in Mission Control (which always shows the Dock) it is a thin sliver. The Dock's position is left alone.
- **Translucency** — the bar is translucent (vibrancy) automatically; enabling **Reduce Transparency** in System Settings forces an opaque bar.
- **Spotlight button** — simulates `Cmd+Space` via `CGEvent` to open Spotlight. This depends on the standard Spotlight shortcut not being remapped.
- **Permissions** — Accessibility is polled every 2 seconds until granted; until then a menu-bar item explains what to do, then the app starts.
- **Updates** — a daily check of the GitHub release feed (ETag-cached, so routine checks cost no API quota). Installing verifies the download's SHA-256 and code signature, swaps the bundle in place via a short-lived helper, reconciles the Accessibility grant, and relaunches. See [docs/AUTO_UPDATE.md](docs/AUTO_UPDATE.md).

## Troubleshooting

| Problem | Fix |
|---|---|
| Taskbar never appears | Grant **Accessibility** permission; quit and relaunch. The app cannot run without it |
| Thumbnails don't show; window list appears instead | Grant **Screen Recording** permission in System Settings to enable thumbnails; the window list is the fallback when capture is unavailable |
| Thumbnails are black/empty | Screen Recording was granted after launch — relaunch OpenTaskbar |
| Spotlight button does nothing | The shortcut was remapped or Spotlight is disabled; OpenTaskbar simulates `Cmd+Space` |
| Taskbar hidden | A fullscreen window is active (disable "Hide Taskbar on Fullscreen"), or check "Show on All Screens". On a fullscreen Space, move the pointer to the bottom edge to reveal it |
| Dock is gone after an OpenTaskbar crash | If OpenTaskbar crashed and the Dock wasn't restored, bring it back with `defaults write com.apple.dock autohide -bool false && defaults delete com.apple.dock tilesize; killall Dock` (see [Restore the Dock after a crash](#restore-the-dock-after-a-crash)) |
| Gatekeeper blocks the app ("Apple cannot check it…" / "unidentified developer") | Expected for ad-hoc-signed browser downloads. On **macOS 15+**, right-click → Open no longer works — use **System Settings → Privacy & Security → Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/OpenTaskbar.app`. The [one-line `curl` installer](#from-a-release) avoids this entirely |
| Access granted but permissions reset after an update | Ad-hoc release builds change signature between versions; re-grant Accessibility / Screen Recording once after updating. Releases signed with a stable identity do not have this issue |
| Build fails with codesign error | `Scripts/build.sh` signs with the first stable identity it finds and otherwise falls back to ad-hoc signing (`--sign -`), so this is unlikely. If you want the Accessibility grant to survive local rebuilds, run `Scripts/setup-signing.sh` once |

### Restore the Dock after a crash

OpenTaskbar saves the Dock's state before hiding it and normally restores it on a clean quit or an expected crash (signal or uncaught exception). If the app crashes hard or is force-killed and the Dock stays hidden, restore it manually. Open Terminal and run:

```bash
defaults write com.apple.dock autohide -bool false && defaults delete com.apple.dock tilesize; killall Dock
```

This turns autohide off (so the Dock is always visible), returns the icons to the default size and relaunches it. To restore the exact state OpenTaskbar backed up to `~/.config/opentaskbar/dock-state.plist` instead — for example if you had autohide enabled before — read the saved value and apply it:

```bash
AUTOHIDE=$(/usr/libexec/PlistBuddy -c "Print :autohide" "$HOME/.config/opentaskbar/dock-state.plist" 2>/dev/null)
defaults write com.apple.dock autohide -bool "${AUTOHIDE:-false}"
TILESIZE=$(/usr/libexec/PlistBuddy -c "Print :tilesize" "$HOME/.config/opentaskbar/dock-state.plist" 2>/dev/null)
defaults write com.apple.dock tilesize -float "${TILESIZE:-48}"
killall Dock
```

## Privacy

- **No telemetry or analytics.** Automatic update checks are enabled by default and contact the GitHub Releases API over HTTPS once a day to look for a new version. If you install an update, OpenTaskbar also downloads its release archive (and may request its checksum sidecar) from GitHub. The release installer likewise downloads from GitHub when you run it. GitHub receives ordinary request metadata, such as your IP address and request headers; OpenTaskbar does not send your settings, window titles, app usage, or diagnostic logs.
- **Local logs only** — a debug log is written to `/tmp/opentaskbar.log`; crash state to `/tmp/opentaskbar.crash`. These logs are not uploaded. Disable **Automatically Check for Updates** in Preferences → Updates to stop scheduled update checks.
- **Permissions are scoped** — Accessibility is used solely to control windows; Screen Recording is used to render your own thumbnails on hover and, when **Show Windows From All Spaces** is enabled, to read window titles from other Spaces.
- **Private API** — window identification uses the private `_AXUIElementGetWindow` symbol, loaded at runtime via `dlsym`. This is why OpenTaskbar cannot be distributed through the Mac App Store. The prebuilt release is not notarized with an Apple Developer ID — verify the build from source if you'd prefer.

## FAQ

**Does it replace the Dock?** It hides the Dock while running; the Dock is restored on quit (or automatically after a crash). You can keep both by using OpenTaskbar in *Dock* style mode.

**Will it break my setup?** It changes the Dock's autohide preference and, if **Shrink Dock in Mission Control** is enabled, its icon size; both are backed up first. All settings live in `UserDefaults`; uninstalling is just deleting the app.

**Why does it need Accessibility?** The same reason Dock-alternative and window-management apps do — controlling other apps' windows requires the Accessibility API. Without it, the taskbar is display-only.

**Why does macOS warn "Apple cannot check it for malicious software"?** The prebuilt release is ad-hoc signed because the project has no Apple Developer ID (required for notarization). This is how many open-source Mac utilities (e.g. yabai, SketchyBar) ship — the app is distributed with its source code and the AGPL license notice so you can verify and build it yourself if you wish. To avoid the prompt entirely, install with the one-line `curl` installer (`curl` never applies the quarantine attribute). If you downloaded the zip through a browser, the one-time override is **System Settings → Privacy & Security → Open Anyway** on macOS 15+, **right-click → Open** on macOS 14, or `xattr -dr com.apple.quarantine /Applications/OpenTaskbar.app`.

**Can I contribute?** Yes — see [Contributing](#contributing).

## Contributing

Contributions are welcome! Please read **[AGENTS.md](AGENTS.md)** first — it documents the architecture, coding conventions (pure AppKit, programmatic Auto Layout, no third-party dependencies), and known pain points.

- Open an issue for bugs (include macOS version and permission state) or feature requests
- Keep pull requests focused; verify `swift build` and `swift test` succeed before submitting
- Tests live in `Tests/OpenTaskbarTests/` — improving coverage of the AppKit/AX-driven flows is a great first contribution

## License

[GNU Affero General Public License v3.0](LICENSE) — see [LICENSE](LICENSE) for the full text.

OpenTaskbar is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General Public License as published by the Free Software Foundation, version 3. This program is distributed in the hope that it will be useful, but **without any warranty**; without even the implied warranty of merchantability or fitness for a particular purpose.
