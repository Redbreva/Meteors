---
title: Meteors
subtitle: macOS Native Edition — Version 1.2
cover: ../00_title.png
cover_alt: Meteors 2027 Hi-Res Edition title screen
palette: 08162C 007EA8 E6F7FF
picture_width: 248
---

A faithful native macOS recreation and **2027 Hi-Res HDR** reimagining of **Neil Raine’s** classic 1982 Acornsoft BBC Micro space shooter **Meteors** — built from the original BBC Micro source code and shape tables, with zero external runtime dependencies.

Pilot your starfighter across a drifting nebula asteroid belt, shatter sunlit cratered rocks into glowing cyan fragments, outshoot armoured crimson and magenta saucers, and switch live (**F12**) at any moment between the **2027 Hi-Res HDR** edition (with stereo synthwave music) and the authentic **1982 BBC Micro MODE 1** classic!

# Background

*Meteors* was written by **Neil Raine** and published by **Acornsoft** in 1982 for the BBC Micro, where it became one of the definitive home-computer conversions of Atari’s *Asteroids* (1979).

This edition adds a **2027 Hi-Res HDR** mode (nebula backdrop, ringed gas giant, shaded titanium starfighter, cratered asteroids, bloom, shockwaves, and stereo synthwave music) alongside the authentic 1982 gameplay and DualSense / Xbox controller support.

# Gallery

| ![Gameplay — 2027 Hi-Res HDR](../01_gameplay_hires.png) | ![Small magenta saucer (Hi-Res)](../02_saucer_hires.png) |
|---|---|
| ![Explosions & shockwaves (Hi-Res)](../03_explosion_hires.png) | ![Authentic 1982 BBC Micro mode (F12)](../07_bbc_micro.png) |

# How to Play

- **Goal:** Destroy every meteor on the screen to advance to the next **Sheet**. Each new sheet starts with more meteors moving faster.
- **Splitting Rocks:** Large meteors split into **two medium** meteors; medium meteors split into **two small** meteors; small meteors vanish when hit.
- **Saucers:** After the first six **large crimson saucers** (which fire wildly), **small magenta saucers** appear — smaller, faster, worth **1,000 points**, and aiming straight for your ship!
- **Hyperspace:** Teleports you to a random spot on the screen and stops your drift — but roughly **1 in 6** jumps destroys your ship on re-entry.
- **Scoring:** Large meteor **20** · Medium meteor **50** · Small meteor **100** · Large saucer **200** · Small saucer **1,000**.
- **Lives:** Start with **3 ships** and earn an **extra ship every 10,000 points**. You respawn in the centre once the safe zone is clear of meteors and saucers.

# The Screen & Function Keys

The game runs in a fixed **4:3 picture (1024 × 768)** above a strip of twelve red BBC function keys, inside an aspect-locked window that scales cleanly in full screen.

- **Top bar:** your **SCORE** (left), the **HIGH** score (centre), and the current **SHEET** (right).
- **Bottom bar:** spare ships (left), current display mode and status (centre), and active control mode (right).
- **Function-key strip:** press a function key or click it directly. Blue keys are active; dimmed keys are unavailable right now.

## Function Keys

| Key | What It Does |
|---|---|
| F1 | **PLAY** from the title screen; **RESUME** when paused |
| F2 | **PAUSE** and resume gameplay |
| F3 | **SOUND** effects on / off |
| F4 | **MUSIC:** procedural 2027 synthwave soundtrack on / off (Hi-Res mode) |
| F5 | **HI-SCORES:** view the Meteors Hall of Fame (title screen) |
| F6 | **CONTROLS:** view keyboard and controller bindings and battery level (title screen) |
| F7 | **BRIEFING:** rules, scoring, and saucer notes (title screen) |
| F8 | **CONTROL:** switch between **KEYS** and **JOYSTICK** (when a controller is connected) |
| F9 | Unused |
| F10 | **FULLSCRN:** toggle full screen |
| F11 | **END GAME / TITLE:** end the current run and return to the title screen |
| F12 | **HI-RES:** switch live between **2027 Hi-Res HDR** and **1982 BBC Micro** modes |

# Controls & Game Controllers

The keyboard always works. When a DualSense or Xbox controller is connected, press **F8** (on the title screen or while paused) to switch to **JOYSTICK** mode with haptic rumble and light-bar feedback. If a controller disconnects or its battery runs flat mid-game, **Meteors pauses automatically** — reconnect to resume straight back on controller, or keep playing on keyboard. A non-blocking low-battery banner also appears when controller charge drops to **20% or below**. You can also pause or end the current game from the **Game** menu in the macOS menu bar.

| Action | Keyboard | DualSense / Xbox (F8 JOYSTICK) |
|---|---|---|
| Start | Space, Return, or F1 | ✕ / A |
| Rotate Left | ←, A, Z, or Caps Lock | Left stick or D-pad ← |
| Rotate Right | →, D, X, or Ctrl | Left stick or D-pad → |
| Thrust | ↑, W, or Shift | L2 / LT or R2 / RT |
| Fire (max 4 shots) | Space, Return, or J | ✕ / A or R1 / RB |
| Hyperspace | H, ↓, S, or Tab | □ / X or L1 / LB |
| Pause / Resume | F2, P, or Esc | Options / Menu (✕ / A or ○ / B to resume) |
| Close Page | Esc or same F-key | ○ / B |
| Sound / Music | F3 · F4 | — |
| Display / Full Screen / End Game | F12 or G · F10 (⌃⌘F) · F11 | — |

# Display, Audio & Saves

- **Display Modes:** Press **F12** (or **G**) at any time to switch live between **2027 Hi-Res HDR** (nebula backdrop, shaded ships and asteroids, dynamic lighting, bloom, shockwaves) and the authentic **1982 BBC Micro MODE 1** picture. Press **F10** (or **⌃⌘F**) for full screen. The first time you play, the game starts in the BBC Micro picture; after that it starts in whichever you used last.
- **Audio:** Stereo audio adapts automatically — warm procedural **2027 synthwave music** (**F4**) and stereo-panned sci-fi effects (**F3**) in Hi-Res, or authentic BBC Micro chip tones (laser sweep, saucer warble, accelerating heartbeat, explosions) in classic mode.
- **Saved Progress & High Scores:** Top-10 Hall of Fame (seeded with the original *Acornsoft* 1,000-point table) saves automatically in `~/Library/Application Support/Meteors/highscores.json`.
# Credits

- **Original game:** *Meteors* (1982) by **Neil Raine** / **Acornsoft** (BSD 3-Clause, `Copyright (c) 1990, Neil Raine`).
- **macOS Edition:** Native Swift, AppKit, Metal, AVFoundation, GameController, and CoreHaptics — zero external dependencies.
