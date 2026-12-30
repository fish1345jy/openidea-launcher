# OpenIDEA Launcher

English | [简体中文](README_ZH.md)

**Switch to [OpenIDEA](https://github.com/l0ng-ai/openidea) without losing easy access to your existing Java projects.**

OpenIDEA Launcher is a lightweight, native macOS menu bar app that brings your OpenIDEA, IntelliJ IDEA and JetBrains Toolbox project history into one searchable list. Press a global shortcut to find and open a project in OpenIDEA, without browsing folders or rebuilding a list of favorites.

**[Download for macOS](https://github.com/fish1345jy/openidea-launcher/releases/latest)** · [Build from source](#option-2-build--install-from-source) · [Report an issue](https://github.com/fish1345jy/openidea-launcher/issues)

macOS 13+ · Apple Silicon & Intel · Swift + AppKit · No third-party dependencies · MIT

## 10-second demo

![Illustrated demo: press the global shortcut, search for a sample project, and open it in OpenIDEA](docs/demo.gif)

*Illustrated workflow using sample projects, not a screen recording.* [MP4 version](docs/demo.mp4)

## Quick start

1. Install the launcher using the download or source build instructions below.
2. Press `⇧⌘Y` from any app to open the search panel.
3. Type a project name or abbreviation (e.g. `oa` to find `order-api-service`), then press Enter to open it in OpenIDEA.

Existing project records are discovered automatically where available. If a project is not in your IDE history, add its workspace folder to the scan directories. The launcher reads existing IDE history; it does not migrate project files or modify IDE settings.

## Requirements

- **macOS**: macOS 13.0 (Ventura) or later (Universal binary supporting both Apple Silicon and Intel Macs)
- **IDE**: [OpenIDEA](https://github.com/l0ng-ai/openidea) installed

## Installation

### Option 1: Download the prebuilt app

1. Open the [latest release](https://github.com/fish1345jy/openidea-launcher/releases/latest) and download the macOS Universal ZIP from Assets (not the source code archive).
2. Check the archive's SHA-256 against the checksum published with the release if you want to verify the download.
3. Extract the archive, move `OpenIDEA Launcher.app` to `/Applications`, then launch it.

> **Signing and first launch:** The current release is ad-hoc signed and has not been notarized by Apple. macOS may reject the first launch. Review the source and download provenance before running it; see [Apple's guidance on opening downloaded apps](https://support.apple.com/en-us/102445). You can also build from source below. The app's interface is currently in Simplified Chinese.

### Option 2: Build & Install from Source

No full Xcode installation is required—only Apple's Xcode Command Line Tools (install via `xcode-select --install` if needed):

```bash
git clone https://github.com/fish1345jy/openidea-launcher.git
cd openidea-launcher
./build.sh
cp -R "build/OpenIDEA Launcher.app" /Applications/
open "/Applications/OpenIDEA Launcher.app"
```

> If you prefer SSH, replace the first command with `git clone git@github.com:fish1345jy/openidea-launcher.git`.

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
