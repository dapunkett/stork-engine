<div align="center">

<img src="assets/images/icon.png" alt="Stork Engine" width="140" />

# 🐦 Friday Night Funkin' — Stork Engine

**A modern, mod-first Friday Night Funkin' engine built for buttery-smooth gameplay
and a painless content pipeline.**

![Version](https://img.shields.io/badge/version-1.1.0-4c9aff?style=flat-square)
![Platforms](https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-2ea44f?style=flat-square)
![Haxe](https://img.shields.io/badge/Haxe-4.3.7-f7a942?style=flat-square)
![HaxeFlixel](https://img.shields.io/badge/HaxeFlixel-6-blue?style=flat-square)
![License](https://img.shields.io/badge/license-Apache%202.0-green?style=flat-square)

</div>

---

## ✨ Highlights

Stork Engine ships with a set of gameplay refinements focused entirely on *feel*:

- **Hold Cover system** — a glowing sustain cover that tracks each strum, with a proper
  end-splash that only fires when the hold is actually completed. Release early and it
  simply vanishes — no fake splash.
- **"Oil-smooth" health bar** — frame-rate-independent exponential smoothing, so the bar
  glides instead of snapping, no matter your FPS.
- **V-Slice style icon bopping** — icons pop instantly on the beat and ease back down over
  a BPM-aware duration, staying vertically centred on the bar as they grow.
- **Live hold scoring** — the score ticks up point-by-point while a sustain is held.
- **Readable score formatting** — thousands separators (`1,000` instead of `1000`).
- **Clean HUD** — only the score sits below the health bar.
- **Frozen sing animations** — characters hold their last frame instead of looping or
  dropping back to idle during long sustains.

---

## 🎮 Features

### Player

- Rewritten input system with proper hit windows
- Accuracy, misses and combo-break tracking
- Opponent mode and co-op play
- Controls rebinding for both players, downscroll, ghost tapping
- Detailed FPS counter with advanced diagnostics (**F3**)
- Discord Rich Presence integration
- Video cutscene support
- Week 7 story content with fully softcoded cutscenes
- Memory-conscious rendering — most of the game runs under 500 MB, with an optional
  `Low Memory Mode` for heavier stages

### Modding

- **Everything is data-driven.** Characters, stages, weeks and songs are XML/JSON — no
  recompiling required to change them.
- **Scripting** via an extended HScript with imports, public/static variables, maps and
  abstract support. Write `boyfriend` instead of `PlayState.boyfriend`.
- **New song layout** — `songs/<name>/` with `meta.json`, per-difficulty charts, per-song
  scripts and cleanly separated audio.
- **Softcoded states** — any state or substate can be overridden from a script.
- **Mods & addons** stack on top of the base game. Press **TAB** on the main menu to manage them.
- **5 languages** built in: English, Spanish, Italian, Polish, Portuguese.

### Editors

| Editor | Status |
| --- | --- |
| Charter (chart editor) | ✅ Mature, with undo/redo and waveform support |
| Character editor | ✅ Full animation & offset editing |
| Stage editor | ✅ Layered stage construction |
| Alphabet editor | ✅ Custom text font creation |

All editors warn you about unsaved work and support undo/redo history.

---

## 📥 Download

Grab the latest build from the **[Releases](../../releases)** page, or from the
**[Actions](../../actions)** tab for the newest experimental builds
*(requires a GitHub account)*.

Just unzip and run `StorkEngine.exe`.

---

## 🛠 Building from source

### Requirements

| | |
| --- | --- |
| **Haxe** | [4.3.7](https://haxe.org/download/version/4.3.7/) — use this exact version, not newer |
| **Git** | [git-scm.com](https://git-scm.com/) — keep the installer at its defaults |
| **C++ compiler** | Visual Studio Build Tools 2022 *(Windows)* · Xcode *(macOS)* · `gcc`/`g++` *(Linux)* |
| **Editor** | VS Code with the [Haxe](https://marketplace.visualstudio.com/items?itemName=nadako.vshaxe) and [Lime](https://marketplace.visualstudio.com/items?itemName=openfl.lime-vscode-extension) extensions |

### Setup

```bash
git clone https://github.com/dapunkett/stork-engine.git
cd stork-engine
```

Then run the setup script for your platform from the `building/` folder:

- **Windows:** `building\setup-windows.bat`
- **macOS / Linux:** `building/setup-unix.sh`

This installs the engine's libraries and builds Lime. Expect **10–20 minutes**.

> [!NOTE]
> A warning like `repository requires reformatting` is harmless — ignore it and **do not**
> run the command it suggests, as it will break the installed libraries.

### Compile

```bash
haxelib run lime build windows -nocffi
```

Swap `windows` for `mac` or `linux` as needed. The first build takes **10–40 minutes**;
afterwards only changed files are recompiled, which is much faster.

The executable lands in `export/release/windows/bin/`.

There are also convenience scripts in `building/` — run one with `-help` to see its options.

---

## 🌍 Platform support

- [x] **Windows** x64
- [x] **macOS** Universal
- [x] **Linux** x64
- [ ] Web (HTML5)
- [ ] Mobile

---

## 📄 License

This project is licensed under the **Apache License 2.0** — see [LICENSE](LICENSE) for the
full text.

Friday Night Funkin' is created by **[Ninjamuffin99](https://github.com/ninjamuffin99)** and
the **[Funkin' Crew](https://github.com/FunkinCrew)**.

---

## 🙏 Credits

- **[Funkin' Crew](https://github.com/FunkinCrew)** — Friday Night Funkin'
- **[flixel-animate](https://github.com/MaybeMaru/flixel-animate)** team — Animate Atlas support
- **Smokey555** — Animate Atlas to spritesheet conversion
- **[MAJigsaw77](https://github.com/MAJigsaw77)** — [hxvlc](https://github.com/MAJigsaw77/hxvlc)
  (video playback) and [hxdiscord_rpc](https://github.com/MAJigsaw77/hxdiscord_rpc) (Discord integration)
- **[HaxeFlixel](https://haxeflixel.com/)** and the Haxe/OpenFL community

<div align="center">
<sub>Built with 🐦 for the FNF modding community</sub>
</div>
