<p align="center">
  <img src="docs/macpip/icon.png" width="96" alt="Kleam app icon">
</p>

# Kleam

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)

Kleam is a free, open-source **menubar app for macOS** that plays satisfying keyboard (and mouse) sounds as you type. A matching web preview in this repo lets you try the sound engine in the browser.

Switch packs are **descriptive sound profiles** made with original synthesis — not official switch products and not third-party recordings.

**[Download for Mac](https://github.com/sudoceohq/kleam/releases/latest)** · **[Try the live preview](https://sudoceohq.github.io/kleam/)**

Apple silicon · macOS 14+ · ad-hoc signed

<p align="center">
  <img src="docs/macpip/site.png" alt="Kleam browser preview with switch packs, controls, and on-screen keyboard">
</p>

<p align="center">
  <img src="docs/macpip/menu.png" width="48%" alt="Kleam menubar: volume, switch pack, spatial audio, and mute hotkey">
  <img src="docs/macpip/switches.png" width="48%" alt="Kleam switch pack list in the menubar">
</p>

## Inside the app

- Seven original switch packs: Cardboard, Cream, Crystal Purple, Japanese Black, Milky Yellow, Oreo, and Super Red
- Distinct up/down keystrokes, mouse clicks, spatial audio, and randomized pitching
- Output-device picker, a mute hotkey (`⌃⌥⌘K`), and auto-mute while the microphone is in use
- Quiet menubar presence — the icon strikes through while muted, including during a call

## Download for Mac

The latest GitHub Release includes `Kleam-vX.Y.Z-macos.zip`. That link always points at the current build, so it will not go stale as versions ship.

**[Download for Mac](https://github.com/sudoceohq/kleam/releases/latest)**

Unzip the archive, copy `Kleam.app` somewhere convenient (for example `~/Applications`), and launch it.

### Install with Homebrew

```sh
brew install --cask sudoceohq/tap/kleam
```

Kleam is not notarized, so on first launch macOS blocks it; approve it in **System Settings → Privacy & Security → Open Anyway**, then grant Accessibility. After `brew upgrade --cask kleam` you may need to re-grant Accessibility.

| Requirement | Detail |
|-------------|--------|
| Chip | Apple silicon (arm64) |
| OS | macOS 14 or later |
| Signature | Ad-hoc signed — not notarized, not distributed through the App Store |

On first launch, macOS may warn that the developer cannot be verified. That is expected for an ad-hoc signed build. Confirm the app in **System Settings → Privacy & Security** if prompted, then grant Accessibility.

### Accessibility

Kleam listens for key events in other apps via macOS **Accessibility**. On first launch (and after rebuilding/re-signing), grant access:

**System Settings → Privacy & Security → Accessibility → enable Kleam**

If sound only works inside Kleam’s own UI, Accessibility is not granted (or needs to be toggled off and on again after a new build).

## Browser preview

The same sound engine runs in the browser: **[https://sudoceohq.github.io/kleam/](https://sudoceohq.github.io/kleam/)**.

To run it locally, you need Node.js 20+.

```bash
npm install
npm run dev
```

Open the URL Vite prints (usually `http://localhost:5173`). Press keys or use the on-screen keyboard to hear sounds.

```bash
npm run build    # production bundle in dist/
npm run preview  # serve the production build
```

## Build from source

Requires macOS 14+, Apple silicon, and Xcode Command Line Tools (`swiftc`, `xcrun`).

```bash
bash macos/build.sh
```

That produces an **ad-hoc signed** `dist/Kleam.app` (`codesign --sign -`). Copy it somewhere convenient (for example `~/Applications`) and launch it. Grant Accessibility again after a new signature.

## Regenerating sounds

Packs already live in the repo. Re-run synthesis only when you are changing the generator:

```bash
python3 macos/scripts/synthesize_switches.py
```

## Project layout

| Path | Role |
|------|------|
| `src/` | Web UI + browser audio engine |
| `public/sounds/` | Web sound banks |
| `macos/Kleam/` | Menubar SwiftUI app |
| `macos/build.sh` | Ad-hoc signed app bundle |
| `docs/macpip/` | Product screenshots used in this README |

## Releases

[Release Please](https://github.com/googleapis/release-please) opens a pull request on `main` when conventional commits land (`feat`, `fix`, and similar). Merging that pull request tags the version, updates `CHANGELOG.md`, and uploads `Kleam-vX.Y.Z-macos.zip` (arm64, macOS 14+) to the GitHub Release.

## License

Apache License 2.0. See [LICENSE](LICENSE).
`macos/scripts/import_mit_packs.py` is unused; Kleam does not ship those recordings.

## Disclaimer

Kleam is an independent project and is **not affiliated with, endorsed by, or associated with** Klack, Keychron, Cherry, Gateron, NovelKeys, Everglide, or Flurples.
