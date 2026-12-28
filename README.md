# Meteors — v1.2 (2027 Hi-Res & BBC Micro Edition for macOS)

A native macOS port of **Meteors**, Neil Raine's 1982 Acornsoft space shooter for the BBC Micro, built from the original source code and shape tables. Play it with the authentic 1982 BBC Micro MODE 1 picture and sounds, or press **F12** at any time for new 2027 Hi-Res HDR artwork.

![Meteors title screen](docs/00_title.png)

**[Download the latest version](https://github.com/Redbreva/Meteors/releases/latest)** — includes the illustrated PDF User Guide inside the `.dmg` and `.zip` download.

## The game

Destroy every meteor on the screen to reach the next **Sheet**, where more of them move faster:

1. **Splitting rocks:** a large meteor splits into two medium ones, a medium one into two small ones, and a small one vanishes: **20**, **50** and **100** points.
2. **Saucers:** the first six are large and fire wildly (**200** points). After that come small ones, which aim straight for your ship (**1,000** points).
3. **Hyperspace:** jumps to a random spot and stops your drift, but about 1 jump in 6 destroys your ship.
4. **Lives:** you start with **3 ships** and earn another every **10,000** points.

## What's New in v1.2

- **A new title page**, like the other games in the series: the title, how to start and the best three scores, over a drifting field of meteors.
- **Meteors without outlines**: the Hi-Res rocks no longer have a coloured line round them, in the game and on the app icon.
- **A clean start**: the key or button that starts a game is no longer also taken as your first move or shot in it.

## What Was New in v1.1

The first version to download.

- **The game starts in the BBC Micro picture the first time** you play, then in whichever you last chose with `F12`.

## Gallery

| Gameplay in Hi-Res | Small saucer in Hi-Res |
|---|---|
| ![Gameplay in Hi-Res](docs/01_gameplay_hires.png) | ![A small magenta saucer in Hi-Res](docs/02_saucer_hires.png) |
| **BBC Micro mode (F12)** | **Controls (F6)** |
| ![The game in BBC Micro mode](docs/07_bbc_micro.png) | ![Controls page](docs/05_controls.png) |

## Features

- **Two editions in one:** switch live with **F12** (or **G**) between the authentic **1982 BBC Micro MODE 1** picture and **2027 Hi-Res HDR**, with a nebula backdrop, shaded ships and rocks, bloom and shockwaves.
- **Two sets of sound:** BBC Micro chip tones, or stereo effects and synthwave music in Hi-Res.
- **Controller support:** DualSense and Xbox controllers with rumble, light bar cues, a low-battery warning, and auto-pause on disconnect.
- **Top Ten high scores:** saved automatically between games.

## Installing

You need an Apple Silicon Mac with macOS 14 or later.

1. Download the `.dmg` from the [latest release](https://github.com/Redbreva/Meteors/releases/latest) and open it.
2. Drag **Meteors.app** to **Applications**.
3. The app is not notarised by Apple, so macOS may block it the first time. If it does, open **System Settings > Privacy & Security** and choose **Open Anyway**.

## Controls

| Action | Keyboard | PlayStation / Xbox |
|---|---|---|
| Start | `Space`, `Return`, or `F1` | Cross / A |
| Rotate | `←` / `→`, `A` / `D`, `Z` / `X`, or `Caps Lock` / `Ctrl` | D-pad or left stick |
| Thrust | `↑`, `W`, or `Shift` | L2 / LT or R2 / RT |
| Fire (4 shots at most) | `Space`, `Return`, or `J` | Cross / A or R1 / RB |
| Hyperspace | `H`, `↓`, `S`, or `Tab` | Square / X or L1 / LB |
| Pause / Resume | `P`, `Esc`, or `F2` | Options / Menu |
| Sound / Music | `F3` / `F4` (Hi-Res) | — |
| High scores / Controls / Briefing | `F5` / `F6` / `F7` | Circle / B to return |
| Input mode (Keys / Joystick) | `F8` | — |
| Full screen | `F10` | — |
| End game | `F11` | — |
| Hi-Res / BBC Micro | `F12` or `G` | — |

## Building from source

You need Xcode or the Swift 5.10 (or later) toolchain. The shared [BBCGameKit](https://github.com/Redbreva/BBCGameKit) package is fetched automatically.

```zsh
./run_tests.sh          # run the tests
./bundle_app.sh         # build and sign Meteors.app
./package_release.sh    # also make the .dmg, .zip and checksums
```

Everything is built in `~/Developer/Builds/Meteors`. Set `METEORS_BUILD_DIR` to use another folder.

### In a browser

`Web` builds the same game for a web browser, from the same source: see [Web/README.md](Web/README.md). It is not part of the
Mac downloads, and the Mac app doesn't need it.

## Credits

- **Original game:** *Meteors* (1982) by **Neil Raine**, published by **Acornsoft**. Its source is used under the BSD 3-Clause licence in [LICENSE](LICENSE).
