# BLACKTAIL — Alley Run



![Platform](https://img.shields.io/badge/platform-Android-3DDC84?logo=android&logoColor=white)




![Engine](https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white)




![Language](https://img.shields.io/badge/GDScript-blue)




![License](https://img.shields.io/badge/license-MIT-green)




![Offline](https://img.shields.io/badge/works-offline-black)



An offline 2D side-scrolling endless runner for Android. Play as a black cat with amber eyes, racing across hand-drawn Indian rooftops. Jump between buildings, dodge rooftop obstacles, slide under hanging rugs and cables, and collect fish.

Maintained by [teja-bot5](https://github.com/teja-bot5).

---

## 📥 Download for Android

![The cat racing across painted Vijayawada rooftops](docs/gameplay.jpg)

**[⬇️ Download BLACKTAIL v2.0.0 — Android APK](https://github.com/teja-bot5/blacktail-alley-run/releases/latest/download/blacktail-alley-run-debug.apk)**

1. Download `blacktail-alley-run-debug.apk` with the link above.
2. Open the downloaded APK on your Android phone.
3. If prompted, allow installation from your browser or file manager.
4. Install and play. Coming from v1.0.0? Uninstall it first, just this once.

v2.0.0 is the only version to install. v1.0.0 is an old build and no longer updated.

> [!WARNING]
> This is a **debug APK** intended for testing. It is not a Play Store release. Android may display a security warning when installing it.

---

## ✨ Features

- 🐈‍⬛ Painted black cat with a real gallop, air flip, belly slide and squash on landing.
- 🏙️ Hand-painted Indian rooftops with Telugu shop boards, in five parallax layers.
- 🌗 The day moves as you run: afternoon, golden hour, dusk, lit-up night, dawn.
- 🚧 Three answers to learn: jump (crate, wall, tank, AC), slide (blue rug, danger board), stay low (kite).
- 🛏️ Charpais that throw you at the sky.
- ⚡ Fish fill the ring around the cat's face. When it is full: zoomies. Smash through everything.
- 🔥 Clean moves and close calls build a combo up to x5.
- 🎯 Three goals at a time. Clearing a set raises your score multiplier for good.
- 📿 Spend fish on five collars. 🥛 Milk gives a heart back.
- 🎵 Music in raga Hindolam that adds veena and dhol as the run heats up.
- 📴 Fully offline. No ads, no accounts, no data collected.

---

## 🎮 Android Controls

| Action | Control |
|--------|---------|
| **Play** | Tap **PLAY** on the home screen |
| **Jump** | Tap anywhere on the screen or use the on-screen cat button |
| **Air flip** | Tap again in the air |
| **Slide** | Swipe down or use the on-screen arrow button |
| **Pause** | Tap the pause button at the top right |
| **Sound** | Tap the speaker to cycle through on, low and off |

---

## 🛠️ Developer Setup

BLACKTAIL is built with **Godot 4.7.2** and **GDScript**.

### Requirements

- [Godot 4.7.2](https://godotengine.org/download/) with the standard editor
- Android export templates and the Android SDK (to build the APK locally)

### Run the Game

Open `project.godot` in Godot and launch the main scene.

### Run Automated Tests

```bash
GODOT=/path/to/godot tools/run_tests.sh
```

The suite runs headless and covers:

- every obstacle at four speeds, right move and wrong move, and the widest gaps
- fairness: bots with human timing error over many seeds; a perfect player must survive and be able to catch **every** fish
- a monkey that mashes random input in every state and checks invariants
- save files: old versions, corrupted data, lost file
- real touch events through the real UI, with a simulated camera cut-out

`tools/run_tests.sh quick` is a shorter pass.

### Build the Android APK

For Android export setup and the complete build configuration, see the [Android build workflow](.github/workflows/android-apk.yml).

---

## 📁 Project Structure

```text
scripts/game.gd          Rules, physics, level stream, input, camera
scripts/rooftop.gd       One building: layout, fairness spacing, fish placement
scripts/prop.gd          Obstacles and the charpai
scripts/cat2d.gd         Cat animation and drawing
scripts/backdrop.gd      Parallax layers          scripts/day.gd    Day-to-night colours
scripts/fx.gd            Dust, debris, popups     scripts/glow.gd   Night lights
scripts/hud.gd, menu.gd  In-run HUD, home, pause, results
scripts/save.gd          Progress on disk         scripts/missions.gd  Goals
scripts/sfx.gd           Sound                    tools/make_audio.py  Renders all audio
assets/art/              Painted sprites (docs/ART.md)
tests/harness.gd         Autopilot and all tests (never exported)
```

---

## ⚠️ Known Limitations

- This is a debug build. A Play Store release still needs a release signing key and an AAB.
- Tested by automation and on a desktop renderer, not yet across many physical phones.

---

## 🐞 Bug Reports and Suggestions

Report bugs or suggest improvements through [GitHub Issues](../../issues). Please include:

- Your Android device model
- Android version
- Steps to reproduce the issue

### Contributing

Contributions should remain focused. Run the test suite before submitting changes:

```bash
tools/run_tests.sh
```

---

## 📄 License

The project's code is released under the [MIT License](LICENSE).

Third-party material retains its own licence and is **not** covered by the MIT License:

| Asset | Licence | Details |
|-------|---------|---------|
| Lilita One, Baloo 2 | SIL Open Font License 1.1 | [`assets/fonts`](assets/fonts) |
| Quaternius cat model | CC0 (used in the earlier 3D prototype) | [`assets/cat/CREDITS.md`](assets/cat/CREDITS.md) |
| `assets/art` | Derived from `docs/art-reference.png` | [`docs/ART.md`](docs/ART.md) |

---

## 🙌 Attribution

BLACKTAIL is maintained by [teja-bot5](https://github.com/teja-bot5). AI assistance was used during development, and the commit history preserves the project's contribution history.
