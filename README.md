# OpenIDEA Launcher

English | [简体中文](README_ZH.md)

A lightweight, native macOS project launcher for [OpenIDEA](https://github.com/l0ng-ai/openidea). Press a global shortcut anywhere to fuzzy-search and open your Java projects—just like Spotlight or JetBrains Toolbox.

Built with pure Swift and AppKit, zero third-party dependencies, no Dock icon, and 100% offline.

## Features

- **Global Shortcut**: Defaults to `⇧⌘Y`. Customize the key combination right inside the launcher panel or from the menu bar, with conflict detection and one-click reset.
- **Automatic Project History Discovery**: Automatically aggregates projects from multiple sources and caches them locally so older projects aren't lost when IDE recent lists roll over:
  - OpenIDEA (`recent.json`, `recent-groups.json`, `history`)
  - IntelliJ IDEA (Ultimate & Community `recentProjects.xml`)
  - JetBrains Toolbox (imports IntelliJ IDEA projects only; skips hidden items and non-IDEA tools)
- **Custom Scan Directories**: Optionally add one or more workspace folders via the menu bar or panel footer. Scans up to 3 levels deep for Maven (`pom.xml`), Gradle (`settings.gradle*`, `build.gradle*`), and `.idea` Java projects, stops at multi-module build roots, and skips `target`, `build`, `node_modules`, etc.
- **Fast Fuzzy Search**: Supports exact, prefix, substring, multi-keyword, alias, subsequence (e.g. `order api` or `oa` → `order-api-service`), and path matching, sorted by most recently opened.
- **Missing Path Cleanup**: Deleted or moved project directories are clearly marked as missing and can be removed from the launcher with one click—without deleting files on disk or modifying IDE config files. If a directory reappears later, it is automatically shown again.
- **Native Launch at Login**: Toggle login auto-start directly from the menu bar via macOS `SMAppService`.
- **100% Local & Private**: No network requests, no analytics, and no hardcoded local paths.

## Requirements

- **macOS**: macOS 13.0 (Ventura) or later (Universal binary supporting both Apple Silicon and Intel Macs)
- **IDE**: [OpenIDEA](https://github.com/l0ng-ai/openidea) installed

## Installation

### Option 1: Build & Install from Source (Recommended)

No full Xcode installation is required—only Apple's Xcode Command Line Tools (install via `xcode-select --install` if needed):

```bash
git clone https://github.com/fish1345jy/openidea-launcher.git
cd openidea-launcher
./build.sh
cp -R "build/OpenIDEA Launcher.app" /Applications/
open "/Applications/OpenIDEA Launcher.app"
```

> If you prefer SSH, replace the first command with `git clone git@github.com:fish1345jy/openidea-launcher.git`.

### Option 2: Prebuilt App (GitHub Releases)

If a prebuilt archive is attached on the [Releases](https://github.com/fish1345jy/openidea-launcher/releases) page:

1. Extract the archive and move `OpenIDEA Launcher.app` to `/Applications`.
2. Because this open-source app uses ad-hoc signing (without a paid Apple Developer ID notarization certificate), macOS Gatekeeper may block the first launch. You can allow it in either way:
   - **Right-click** `OpenIDEA Launcher.app` → **Open** → confirm in the dialog; or
   - Run in Terminal:
     ```bash
     xattr -cr "/Applications/OpenIDEA Launcher.app"
     open "/Applications/OpenIDEA Launcher.app"
     ```

## Usage

| Action | Description |
| --- | --- |
| `⇧⌘Y` | Toggle the launcher search panel (default shortcut) |
| Type query | Fuzzy-search by project name, alias, subsequence, or path |
| `↑` / `↓` | Move selection |
| `Enter` / Click | Open the selected project in OpenIDEA |
| `Esc` / Blur | Dismiss the panel |

### Configuration

- **Change Shortcut**: Click the shortcut badge in the top-right corner of the panel, or click the menu bar icon → `修改快捷键…`, press any new combination (must include at least one of `⌘`, `⌃`, or `⌥`), and press Enter to save.
- **Manage Scan Folders**: Click `扫描目录 ▾` at the bottom of the panel, or open the menu bar icon → `扫描目录`. Grant macOS folder access if prompted when scanning `Documents` or `Downloads`.
- **Remove Missing Projects**: Click the trash button on any row labeled `路径失效`.
- **Launch at Login**: Click the menu bar icon → toggle `登录时启动`.

> Note: The in-app UI labels are currently in Simplified Chinese.

## Development & Testing

Repository layout:

- `main.swift` — Entry point running as an `.accessory` (menu-bar-only) app
- `Projects.swift` — History aggregation (OpenIDEA, IntelliJ IDEA, JetBrains Toolbox), directory scanning, fuzzy search, and missing-entry filtering
- `Launcher.swift` — Menu bar item, Carbon global hotkey registration, `NSPanel` UI, and shortcut recorder
- `Icon.swift` — Programmatic `.icns` icon generator
- `build.sh` — Builds a signed Universal (`arm64` + `x86_64`) `.app` bundle
- `tests/main.swift` — Isolated test suite using a temporary home directory and temporary `UserDefaults`

Run the unit tests (completely isolated from your real local data):

```bash
swiftc Projects.swift tests/main.swift -o /tmp/openidea-launcher-tests \
  && /tmp/openidea-launcher-tests \
  && rm -f /tmp/openidea-launcher-tests
```

## Local Data & Uninstall

All state is stored locally:

- Project history cache: `~/Library/Application Support/OpenIDEA Launcher/history.json`
- Preferences (shortcut, scan folders, SHA-256 digests of removed missing entries): `~/Library/Preferences/io.github.openidea-launcher.plist`

To uninstall:

1. Uncheck `登录时启动` in the menu bar, then quit the app.
2. Delete `/Applications/OpenIDEA Launcher.app` and optionally remove the two local data files above.

## License

Released under the [MIT License](LICENSE).
