---
title: Meteors
subtitle: macOS Native Edition — Version 0.1
cover: ../00_title.png
cover_alt: Meteors BBC Micro Mode 1 title screen
palette: 0A1B33 007799 E6F7FF
---

A faithful native macOS recreation of **Neil Raine’s** classic 1982 Acornsoft BBC Micro space shooter **Meteors** — built from the original BBC Micro source code and shape tables, with zero external runtime dependencies.

Pilot your starfighter across a wrap-around asteroid field, shatter large meteors into drifting fragments, dodge and outshoot wandering red and magenta saucers, and hit hyperspace only when you dare — because re-entry carries a real risk!

# Background

*Meteors* was written by **Neil Raine** and published by **Acornsoft** in 1982 for the BBC Micro, where it became one of the definitive home-computer conversions of Atari’s *Asteroids* (1979).

This **Version 0.1** macOS Native Edition brings the authentic **1982 BBC Micro MODE 1** look, exact 32-angle ship geometry, meteor splitting, large and small saucer behaviour, and retro chip sound effects into the collection’s standard red BBC function-key frame with full DualSense / Xbox controller support.

# Gallery

| ![Title screen](../00_title.png) | ![Gameplay (BBC MODE 1)](../04_gameplay_bbc.png) |
|---|---|
| ![Small magenta saucer](../05_saucer_bbc.png) | ![Controls & battery (F6)](../02_controls.png) |

# How to Play

- **Goal:** Destroy every meteor on the screen to advance to the next **Sheet**. Each new sheet starts with more meteors moving faster.
- **Splitting Rocks:** Large meteors split into **two medium** meteors; medium meteors split into **two small** meteors; small meteors vanish when hit.
- **Saucers:** After the first six **large red saucers** (which fire wildly), **small magenta saucers** appear — smaller, faster, worth **1,000 points**, and aiming straight for your ship!
- **Hyperspace:** Teleports you to a random spot on the screen and stops your drift — but roughly **1 in 6** jumps destroys your ship on re-entry.
- **Scoring:** Large meteor **20** · Medium meteor **50** · Small meteor **100** · Large saucer **200** · Small saucer **1,000**.
- **Lives:** Start with **3 ships** and earn an **extra ship every 10,000 points**. You respawn in the centre once the safe zone is clear of meteors and saucers.

# The Screen & Function Keys

The game runs in a fixed **4:3 picture (1024 × 768)** above a strip of twelve red BBC function keys, inside an aspect-locked window that scales cleanly in full screen.

- **Top bar:** your **SCORE** (left), the **HIGH** score (centre), and the current **SHEET** (right).
- **Bottom bar:** spare ships (left), current status (centre), and active control mode (right).
- **Function-key strip:** press a function key or click it directly. Blue keys are active; dimmed keys are unavailable right now.

## Function Keys

| Key | What It Does |
|---|---|
| F1 | **PLAY** from the title screen; **RESUME** when paused |
| F2 | **PAUSE** and resume gameplay |
| F3 | **SOUND** effects on / off |
| F4 | Unused |
| F5 | **HI-SCORES:** view the Meteors Hall of Fame (title screen) |
| F6 | **CONTROLS:** view keyboard and controller bindings and battery level (title screen) |
| F7 | **BRIEFING:** rules, scoring, and saucer notes (title screen) |
| F8 | **CONTROL:** switch between **KEYS** and **JOYSTICK** (when a controller is connected) |
| F9 | Unused |
| F10 | **FULLSCRN:** toggle full screen |
| F11 | **END GAME / TITLE:** end the current run and return to the title screen |
| F12 | **HI-RES:** BBC Micro mode (Version 0.1) |

# Controls & Game Controllers

The keyboard always works. When a DualSense or Xbox controller is connected, press **F8** (on the title screen or while paused) to switch to **JOYSTICK** mode with haptic rumble and light-bar feedback. If a controller disconnects or its battery runs flat mid-game, **Meteors pauses automatically** — reconnect to resume straight back on controller, or keep playing on keyboard. A non-blocking low-battery banner also appears when controller charge drops to **20% or below**. You can also pause or end the current game from the **Game** menu in the macOS menu bar.

| Action | Keyboard | DualSense / Xbox (F8 JOYSTICK) |
|---|---|---|
| Start | Space, Return, or F1 | ✕ / A |
| Rotate Left | ←, A, Z, or Caps Lock | Left stick or D-pad ← |
| Rotate Right | →, D, X, or Ctrl | Left stick or D-pad → |
| Thrust | ↑, W, or Shift | R2 / RT, Left stick ↑, or D-pad ↑ |
| Fire (max 4 shots) | Space, Return, or J | ✕ / A or R1 / RB |
| Hyperspace | H, ↓, S, or Tab | □ / X, L1 / LB, or L2 / LT |
| Pause / Resume | F2, P, or Esc | Options / Menu (✕ / A or ○ / B to resume) |
| Close Page | Esc or same F-key | ○ / B |
| Sound / Full Screen / End Game | F3 · F10 (⌃⌘F) · F11 | — |

# Display, Audio & Saves

- **Display Mode:** Version 0.1 renders the authentic **1982 BBC Micro MODE 1** 4-colour playfield (Yellow ship, Cyan meteors, Red large saucer/bullets switching to Magenta for the small saucer). Press **F10** (or **⌃⌘F**) for full screen.
- **Audio:** Authentic retro chip-style sound effects (**F3**) including laser sweep, saucer warble, accelerating heartbeat, explosions, and extra-ship chime.
- **Saved Progress & High Scores:** Top-10 Hall of Fame (seeded with the original *Acornsoft* 1,000-point table) saves automatically in `~/Library/Application Support/Meteors/highscores.json`.

# Credits

- **Original game:** *Meteors* (1982) by **Neil Raine**, published by **Acornsoft**. Source released under the BSD 3-Clause License (`Copyright (c) 1990, Neil Raine`).
- **Reference source:** Official Acorn / RISC OS Open `Meteors` archive (`Srce6502` and `s/MetShapes`).
- **macOS Edition:** Native Swift, AppKit, Metal, AVFoundation, GameController, and CoreHaptics build with zero external dependencies.
