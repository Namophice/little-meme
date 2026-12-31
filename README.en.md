# LittleMeme

> 😗An open-source, free, cross-platform meme manager✨

<p align="center">
  <a href="./README.md"><img alt="简体中文" src="https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-8B949E?style=for-the-badge"></a>
  <a href="./README.en.md"><img alt="English" src="https://img.shields.io/badge/English-FF7A45?style=for-the-badge"></a>
</p>

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-FF7A45.svg)](./LICENSE)
![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Android%20%7C%20macOS%20%7C%20Linux-informational)
![Status](https://img.shields.io/badge/status-early%20development-yellow)

---

LittleMeme keeps your memes in one place: import them once, organize them with tags, and grab them whenever you need them.

The current version is `v0.2.0`, available on [GitHub Releases](https://github.com/namophice/little-meme/releases). See [`docs/design/`](./docs/design/) for requirements and design docs (written in Chinese), and [`CHANGELOG.md`](./CHANGELOG.md) for the change log.

### Features

- **Local-first**: your images stay on your device; no network required
- **Bulk import**: import from a folder (recursive by default) or individual files; duplicates are skipped by content hash
- **Tag-based organization**: multiple tags per meme, batch tagging, tag colors, rename-as-merge, automatic cleanup of unused tags
- **Grid gallery**: tag filtering with union results and intersection-first ordering; select all and a multi-select action bar; animated images play only while visible; non-square images are shown in full without cropping
- **Quick access**
  - Click a tile to copy the original image to the clipboard (Windows / Android / Linux), with a light toast confirmation
  - Windows: global hotkey (`Ctrl+Shift+M` by default) opens the main window on the memes page
  - Android: share to other apps via the system share sheet
- **Online search**: submit a keyword explicitly from the main search bar to browse paginated results from an online meme market; clicking a result silently imports and deduplicates it into your local library before copying (desktop) or sharing (mobile)
- **Favorites**: mark frequently used memes and view only favorites from the filter bar
- **Dark mode**: light / dark / follow system
- **Accent color presets**: 8 preset colors (sky by default), applied instantly and persisted
- **Language & custom fonts**: Simplified Chinese / English; choose developer-bundled fonts or generic system families, with bundled Noto Sans SC as the default
- **Desktop settings**: launch at startup, configurable meme files directory, close to tray, window position memory
- **Mobile settings**: persistent foreground-service notification, hide-from-recents option

### Platforms

| Platform | Status |
| ---- | ---- |
| Windows 10/11 (x64) | Supported (v0.2.0) |
| Android | Supported (v0.2.0) |
| macOS (x64 / arm64) | Experimental (not verified on real hardware, feedback welcome) |
| Linux (x64) | Experimental (not verified on real hardware, feedback welcome) |
| iOS | Not planned |

### Download

`v0.2.0` is the current version. Artifacts for each platform are available on [GitHub Releases](https://github.com/namophice/little-meme/releases).

> Note: the Android APK is arm64-v8a only and release-signed. macOS and Linux artifacts are experimental (not verified on real hardware); see below for first-run and runtime notes.

### macOS and Linux notes (experimental)

**macOS**: download the `.dmg`, open it, and drag `Little Meme` into `Applications`. The artifact is unsigned and unnotarized, so Gatekeeper may block the first launch: right-click the app in Finder and choose “Open”, or go to System Settings → Privacy & Security → “Open Anyway”. Tray, global hotkey, clipboard paste and launch-at-login have not been verified on real hardware; feedback via issues is welcome.

**Linux**: download the `tar.gz` portable package, extract it, then run `chmod +x little_meme && ./little_meme`. It requires the `libgtk-3-0` and `libayatana-appindicator3-1` system libraries (preinstalled on most distros; install via your package manager if missing). Tray behavior on desktops without AppIndicator and hotkey / single-instance under Wayland are not verified; feedback welcome.

### Tech stack

Flutter (single codebase for Windows + Android, Material 3 via `material_ui`) · SQLite (drift + sqlite3 3.x) · Riverpod

### Build from source

```bash
# Requires Flutter stable and the platform toolchains
flutter pub get

# Regenerate code after changing database tables or ARB strings
flutter gen-l10n
dart run build_runner build

flutter run -d windows   # or: flutter run -d android
flutter test             # unit and widget tests
```

Release builds:

```bash
flutter build windows --release
flutter build apk --release --split-per-abi
flutter build linux --release        # Linux x64 (experimental)
flutter build macos --release        # macOS (experimental)
```

### Data location

| Platform | Location |
| ---- | ---- |
| Windows | `%APPDATA%\LittleMeme\` |
| Android | App-private storage |
| macOS | `~/Library/Application Support/icu.namophice.littlememe/` |
| Linux | `~/.local/share/icu.namophice.littlememe/` |

Imported files are copied into `memes/` under the data directory, so deleting the originals does not affect your library. On desktop you can change the “meme files directory” in Settings (defaults to a folder under the data directory; the data directory itself is fixed).

### Contributing

Little Meme's contribution window is not officially open yet. See [CONTRIBUTING.md](./CONTRIBUTING.md) for the process, ask usage questions in [Discussions](https://github.com/namophice/little-meme/discussions), report security issues via [SECURITY.md](./SECURITY.md), and open an [issue](https://github.com/namophice/little-meme/issues) with ideas or feature requests.

### Acknowledgements

Thanks to **[斗图啦 (doutula.com)](https://www.doutula.com)** for providing the online meme search source.

> Note: LittleMeme uses public search solely for personal local collection and quick access. All image copyrights belong to their respective original authors and the market. If you are a rights holder and believe any content should be adjusted, please contact us.

### License

Licensed under the [GNU General Public License v3.0](./LICENSE).

Copyright (C) 2026 namophice

---

[简体中文版 →](./README.md)
