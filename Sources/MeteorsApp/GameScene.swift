import AppKit
import BBCController
import BBCFrame
import Foundation
import MeteorsCore

protocol GameSceneHost: AnyObject {
    func toggleFullScreen()
}

final class GameScene {
    static let picW: Float = 1024
    static let picH: Float = 768
    static let topBand: Float = 44
    static let bottomBand: Float = 24

    // Exact BBC Micro MODE 1 palette (from MetSrc gameinit: &11, &26, &33 and S_palette: &11, &15)
    static let bbcRed = color(1.0, 0.14, 0.14)
    static let bbcMagenta = color(1.0, 0.12, 0.96)
    static let bbcCyan = color(0.0, 0.98, 1.0)
    static let bbcYellow = color(1.0, 0.98, 0.10)
    static let bbcWhite = color(0.94, 0.96, 1.0)
    static let bbcMuted = color(0.55, 0.62, 0.72)
    static let bbcPanelBg = color(0.03, 0.05, 0.10, 0.90)
    static let bbcPanelEdge = color(0.0, 0.65, 0.85, 0.85)
    static let bbcGreen = color(0.25, 1.0, 0.45)

    // Playfield rect inside 1024×768 picture (exact 3:1 integer scale -> 960×720? Wait: 1024-960=64, 768-44-24=700!)
    // Use 932×699 (4:3 exact matching 320×240) centred between topBand(44) and bottomBand(24)
    static let fieldW: Float = 928
    static let fieldH: Float = 696
    static let fieldX: Float = (picW - fieldW) * 0.5
    static let fieldY: Float = bottomBand + ((picH - topBand - bottomBand) - fieldH) * 0.5
    static let pxScale: Float = fieldW / Float(MeteorsGame.width) // 2.9 px per BBC pixel

    weak var host: GameSceneHost?
    let renderer: Renderer
    let audio: AudioEngine
    let input: InputManager
    let game: MeteorsGame
    var controllerSession: BBCControllerSession { input.controllerSession }

    var hostViewSize: CGSize = FrameLayout.logical
    var stripRect: CGRect = FrameLayout.fit(FrameLayout.logical).strip
    var stripHover: Int?
    var animTime: Float = 0
    var entryName: String = ""

    private var prevPausePressed = false
    private var prevStartPressed = false
    private var prevBackPressed = false

    init(renderer: Renderer, audio: AudioEngine, input: InputManager, game: MeteorsGame = MeteorsGame()) {
        self.renderer = renderer
        self.audio = audio
        self.input = input
        self.game = game

        input.onFKey = { [weak self] f in self?.pressKey(f) }
        input.onStartOrConfirm = { [weak self] in self?.handleConfirm() }
        input.onEscape = { [weak self] in self?.handleEscape() }
        input.onTextCharacter = { [weak self] ch in
            guard let self, self.game.mode == .highScoreEntry, self.entryName.count < 16 else { return }
            self.entryName.append(ch)
        }
        input.onBackspace = { [weak self] in
            guard let self, self.game.mode == .highScoreEntry, !self.entryName.isEmpty else { return }
            self.entryName.removeLast()
        }
    }

    func pauseIfPlaying() {
        if game.mode == .playing {
            game.togglePause()
            audio.setThrust(false)
            audio.play(.stopSaucer)
        }
    }

    func handleConfirm() {
        switch game.mode {
        case .title:
            if game.subPage != .none {
                game.subPage = .none
            } else {
                startNewGame()
            }
        case .paused:
            game.togglePause()
            controllerSession.clearPauseBanner()
        case .highScoreEntry:
            game.submitHighScoreName(entryName)
            entryName = ""
            input.textEntryActive = false
        case .gameOver, .playing:
            break
        }
    }

    func handleEscape() {
        switch game.mode {
        case .title:
            if game.subPage != .none {
                game.subPage = .none
            }
        case .playing:
            game.togglePause()
            audio.setThrust(false)
        case .paused:
            game.togglePause()
            controllerSession.clearPauseBanner()
        case .highScoreEntry:
            game.submitHighScoreName(entryName)
            entryName = ""
            input.textEntryActive = false
        case .gameOver:
            break
        }
    }

    func startNewGame() {
        controllerSession.clearPauseBanner()
        input.textEntryActive = false
        game.startNewGame()
        input.controllerMonitor.syncStandardEdges()
    }

    func pressKey(_ f: Int) {
        switch f {
        case 1: // PLAY / RESUME
            if game.mode == .title {
                startNewGame()
            } else if game.mode == .paused {
                game.togglePause()
                controllerSession.clearPauseBanner()
            }
        case 2: // PAUSE
            if game.mode == .playing || game.mode == .paused {
                game.togglePause()
                audio.setThrust(false)
                if game.mode == .playing {
                    controllerSession.clearPauseBanner()
                }
            }
        case 3: // SOUND
            audio.enabled.toggle()
        case 5: // HI-SCORES
            if game.mode == .title {
                game.subPage = (game.subPage == .highScores) ? .none : .highScores
            }
        case 6: // CONTROLS
            if game.mode == .title {
                game.subPage = (game.subPage == .controls) ? .none : .controls
            }
        case 7: // BRIEFING
            if game.mode == .title {
                game.subPage = (game.subPage == .briefing) ? .none : .briefing
            }
        case 8: // CONTROL (KEYS / JOYSTICK)
            if game.mode == .title || game.mode == .paused {
                _ = controllerSession.cycleMode()
            }
        case 10: // FULLSCRN
            host?.toggleFullScreen()
        case 11: // END GAME / TITLE
            if game.mode == .playing || game.mode == .paused || game.mode == .gameOver {
                controllerSession.clearPauseBanner()
                audio.silenceAll()
                game.endGameToTitle()
                input.textEntryActive = false
            }
        case 4, 9, 12:
            break // Unused in v0.1 BBC Micro edition
        default:
            break
        }
    }

    func stripKeys() -> [StripKey] {
        let isTitle = game.mode == .title
        let isPlaying = game.mode == .playing
        let isPaused = game.mode == .paused
        let f1Label = isPaused ? "RESUME" : (isPlaying ? "PLAYING" : "PLAY")
        let f1State: StripKey.State = isPlaying ? .on : ((isTitle || isPaused) ? .normal : .dim)
        let f2State: StripKey.State = isPaused ? .on : (isPlaying ? .normal : .dim)
        let f3State: StripKey.State = audio.enabled ? .on : .normal
        let f5State: StripKey.State = isTitle ? (game.subPage == .highScores ? .on : .normal) : .dim
        let f6State: StripKey.State = isTitle ? (game.subPage == .controls ? .on : .normal) : .dim
        let f7State: StripKey.State = isTitle ? (game.subPage == .briefing ? .on : .normal) : .dim
        let f8Available = (isTitle || isPaused) && controllerSession.canToggleF8
        let f8State: StripKey.State = f8Available ? (controllerSession.f8IsHighlighted ? .on : .normal) : .dim
        let f11State: StripKey.State = (isPlaying || isPaused || game.mode == .gameOver) ? .normal : .dim

        return [
            StripKey(label: "F1", title: f1Label, state: f1State),
            StripKey(label: "F2", title: "PAUSE", status: isPaused ? "ON" : "", state: f2State),
            StripKey(label: "F3", title: "SOUND", status: audio.enabled ? "ON" : "OFF", state: f3State),
            StripKey.unused(4),
            StripKey(label: "F5", title: "HI-SCORES", state: f5State),
            StripKey(label: "F6", title: "CONTROLS", state: f6State),
            StripKey(label: "F7", title: "BRIEFING", state: f7State),
            StripKey(label: "F8", title: "CONTROL", status: controllerSession.mode.title, state: f8State),
            StripKey.unused(9),
            StripKey(label: "F10", title: "FULLSCRN", state: .normal),
            StripKey.endGame(isActiveGame: isPlaying || isPaused, state: f11State),
            StripKey(label: "F12", title: "HI-RES", status: "BBC", state: .dim),
        ]
    }

    func update(dt: Double, into frame: FrameData) {
        animTime += Float(dt)
        input.textEntryActive = (game.mode == .highScoreEntry)

        let tickRes = controllerSession.tick(
            dt: dt,
            isPlaying: game.mode == .playing,
            isPaused: game.mode == .paused,
            allowBatteryPopup: game.mode == .playing || game.mode == .paused
        )
        if tickRes.shouldAutoPause && game.mode == .playing {
            game.togglePause()
            audio.setThrust(false)
        }

        // Standard controller menu/pause edge handling
        if let pad = input.controllerMonitor.extendedGamepad {
            let startNow = pad.buttonA.isPressed
            let backNow = pad.buttonB.isPressed
            let pauseNow = pad.buttonMenu.isPressed || (pad.buttonOptions?.isPressed ?? false)

            if pauseNow && !prevPausePressed {
                if game.mode == .playing || game.mode == .paused {
                    pressKey(2)
                }
            }
            if game.mode == .title && startNow && !prevStartPressed {
                handleConfirm()
            } else if game.mode == .title && backNow && !prevBackPressed && game.subPage != .none {
                game.subPage = .none
            } else if game.mode == .paused && (startNow && !prevStartPressed || backNow && !prevBackPressed) {
                game.togglePause()
                controllerSession.clearPauseBanner()
                input.controllerMonitor.syncStandardEdges()
            }
            prevPausePressed = pauseNow
            prevStartPressed = startNow
            prevBackPressed = backNow
        }

        let currentIn = input.currentInput()
        game.update(dt: dt, input: currentIn)

        let events = game.drainEvents()
        for s in events.sounds { audio.play(s) }
        for h in events.haptics { input.playHaptic(h) }
        audio.setThrust(game.mode == .playing && game.ship.active && game.ship.hyperspaceTimer == 0 && currentIn.thrust)
        input.updateLightBar(mode: game.mode, lives: game.lives, saucerActive: game.isSaucerActive)

        buildFrame(into: frame)
    }

    func buildFrame(into frame: FrameData) {
        frame.reset()
        frame.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)

        var world = SpriteBatch(atlas: renderer.atlas)
        var hud = SpriteBatch(atlas: renderer.atlas)
        var hudSprites = SpriteBatch(atlas: renderer.atlas)

        // Playfield subtle border frame inside 1024×768
        world.rect(x: Self.fieldX - 2, y: Self.fieldY - 2, w: Self.fieldW + 4, h: Self.fieldH + 4, color: color(0.14, 0.18, 0.28))
        world.rect(x: Self.fieldX, y: Self.fieldY, w: Self.fieldW, h: Self.fieldH, color: color(0.0, 0.0, 0.0))

        // Draw entities in authentic BBC MODE 1 colours
        let bulletCol = game.activeBulletPaletteIsMagenta ? Self.bbcMagenta : Self.bbcRed

        // Meteors (Cyan)
        for m in game.meteors {
            drawShape(m.size.shapeID, x: m.x, y: m.y, tint: Self.bbcCyan, into: &world)
        }

        // Saucer (Red = large, Magenta = small)
        if let s = game.saucer {
            let sc = (s.kind == .small) ? Self.bbcMagenta : Self.bbcRed
            drawShape(s.kind.shapeID, x: s.x, y: s.y, tint: sc, into: &world)
        }

        // Bullets
        for b in game.bullets {
            drawShape(35, x: b.x, y: b.y, tint: bulletCol, into: &world)
        }

        // Ship (Yellow)
        if game.ship.active && game.ship.hyperspaceTimer == 0 {
            drawShape(game.ship.shapeID, x: game.ship.x, y: game.ship.y, tint: Self.bbcYellow, into: &world)
            // Classic flickering thrust jet when accelerating
            if game.ship.thrusting && Int(animTime * 32) % 2 == 0 {
                let theta = Double.pi * Double(game.ship.shapeID) / 16.0
                let fx = game.ship.x + sin(theta) * 8.0
                let fy = game.ship.y - cos(theta) * 8.0
                let px = Self.fieldX + Float(fx) * Self.pxScale
                let py = Self.fieldY + Float(fy) * Self.pxScale
                world.rect(x: px - 2.5, y: py - 2.5, w: 5, h: 5, color: Self.bbcRed)
            }
        }

        // Ship debris fragments (Yellow)
        for d in game.debris {
            drawShape(d.shapeID, x: d.x, y: d.y, tint: Self.bbcYellow, into: &world)
        }

        // Expanding 8-ray particle bursts (Yellow)
        for e in game.explosions {
            let age = Float(10 - e.ticksRemaining)
            for dot in e.dots {
                if e.ticksRemaining <= dot.startTick {
                    let dist = (age + 1.0) * 1.9
                    let ex = Self.fieldX + Float(e.x + dot.dx * Double(dist)) * Self.pxScale
                    let ey = Self.fieldY + Float(e.y + dot.dy * Double(dist)) * Self.pxScale
                    if ex >= Self.fieldX && ex <= Self.fieldX + Self.fieldW && ey >= Self.fieldY && ey <= Self.fieldY + Self.fieldH {
                        world.rect(x: ex - 1.5, y: ey - 1.5, w: 3, h: 3, color: Self.bbcYellow)
                    }
                }
            }
        }

        // Top HUD bar (44 pt)
        hud.rect(x: 0, y: Self.picH - Self.topBand, w: Self.picW, h: Self.topBand, color: color(0.0, 0.0, 0.0, 0.92))
        hud.rect(x: 0, y: Self.picH - Self.topBand, w: Self.picW, h: 1.5, color: color(0.18, 0.24, 0.36))
        hud.text("SCORE", x: 32, y: Self.picH - 22, size: 13, style: .mono, align: .left, color: Self.bbcCyan)
        hud.text(String(format: "%06d", game.score), x: 96, y: Self.picH - 22, size: 20, style: .mono, align: .left, color: Self.bbcYellow)
        hud.text("HIGH", x: Self.picW * 0.5 - 66, y: Self.picH - 22, size: 13, style: .mono, align: .right, color: Self.bbcCyan)
        hud.text(String(format: "%06d", game.highScore), x: Self.picW * 0.5 - 52, y: Self.picH - 22, size: 20, style: .mono, align: .left, color: Self.bbcYellow)
        hud.text("SHEET", x: Self.picW - 96, y: Self.picH - 22, size: 13, style: .mono, align: .right, color: Self.bbcCyan)
        hud.text(String(format: "%02d", max(1, game.sheet)), x: Self.picW - 32, y: Self.picH - 22, size: 20, style: .mono, align: .right, color: Self.bbcYellow)

        // Bottom HUD bar (24 pt)
        hud.rect(x: 0, y: 0, w: Self.picW, h: Self.bottomBand, color: color(0.0, 0.0, 0.0, 0.92))
        hud.rect(x: 0, y: Self.bottomBand, w: Self.picW, h: 1.0, color: color(0.18, 0.24, 0.36))
        let displayLives = min(game.lives, 10)
        for i in 0..<displayLives {
            hudSprites.sprite("spare_ship", x: 40 + Float(i) * 24, y: 12, w: 16, h: 16, color: Self.bbcYellow)
        }
        let statusCentre: String
        switch game.mode {
        case .title: statusCentre = "ACORNSOFT 1982  ·  BBC MICRO MODE 1"
        case .playing: statusCentre = game.isWaitingForSafeSpawn ? "CLEAR ZONE..." : "1982 BBC MICRO"
        case .paused: statusCentre = "PAUSED"
        case .gameOver: statusCentre = "GAME OVER"
        case .highScoreEntry: statusCentre = "NEW HIGH SCORE"
        }
        hud.text(statusCentre, x: Self.picW * 0.5, y: 7, size: 12, style: .mono, align: .center, color: Self.bbcCyan)
        hud.text(controllerSession.mode.title, x: Self.picW - 32, y: 7, size: 12, style: .mono, align: .right, color: Self.bbcYellow)

        // Screen overlays
        switch game.mode {
        case .title:
            switch game.subPage {
            case .none: drawTitleOverlay(into: &hud)
            case .highScores: drawHighScoresOverlay(into: &hud)
            case .controls: drawControlsOverlay(into: &hud)
            case .briefing: drawBriefingOverlay(into: &hud)
            }
        case .paused:
            drawPausedOverlay(into: &hud)
        case .gameOver:
            hud.rect(x: 280, y: 340, w: 464, h: 96, color: Self.bbcPanelBg)
            hud.rect(x: 280, y: 340, w: 464, h: 2, color: Self.bbcRed)
            hud.rect(x: 280, y: 434, w: 464, h: 2, color: Self.bbcRed)
            hud.text("GAME OVER", x: Self.picW * 0.5, y: 374, size: 42, style: .mono, align: .center, color: Self.bbcYellow)
        case .highScoreEntry:
            drawHighScoreEntryOverlay(into: &hud)
        case .playing:
            break
        }

        if controllerSession.showLowBatteryBanner {
            BBCOverlay.drawLowBatteryBanner(
                percent: controllerSession.lowBatteryToastPercent,
                time: Double(animTime),
                into: &hud
            )
        }

        frame.world = world.items
        frame.hud = hud.items
        frame.hudSprites = hudSprites.items

        var overlay = SpriteBatch(atlas: renderer.atlas)
        KeyStrip.draw(stripKeys(), into: &overlay, strip: stripRect, hover: stripHover)
        frame.overlay = overlay.items
        frame.overlayXform = SIMD4<Float>(0, 0, 1.0 / Float(max(1, hostViewSize.width)), 1.0 / Float(max(1, hostViewSize.height)))
    }

    private func drawShape(_ id: Int, x: Double, y: Double, tint: RGBA, into batch: inout SpriteBatch) {
        let shape = MeteorsShapesData.shape(id)
        let w = Float(shape.width) * Self.pxScale
        let h = Float(shape.height) * Self.pxScale
        let cx = Self.fieldX + Float(x) * Self.pxScale
        let cy = Self.fieldY + Float(y) * Self.pxScale
        batch.sprite("shape_\(id)", x: cx, y: cy, w: w, h: h, color: tint)
    }

    private func drawTitleOverlay(into b: inout SpriteBatch) {
        b.rect(x: 132, y: 540, w: 760, h: 4, color: Self.bbcYellow)
        b.rect(x: 132, y: 368, w: 760, h: 4, color: Self.bbcCyan)
        BBCTitle.draw(
            "METEORS",
            into: &b,
            cx: Self.picW * 0.5,
            cy: 454,
            width: 680,
            maxPixel: 13,
            rows: [
                Self.bbcYellow, Self.bbcYellow, Self.bbcCyan, Self.bbcCyan,
                Self.bbcCyan, Self.bbcRed, Self.bbcRed, Self.bbcYellow,
            ]
        )
        b.text("ACORNSOFT (1982)  ·  BY NEIL RAINE  ·  v0.1", x: Self.picW * 0.5, y: 332, size: 15, style: .mono, align: .center, color: Self.bbcCyan)
        if Int(animTime * 2.2) % 2 == 0 {
            let prompt = controllerSession.isJoystickActive ? "PRESS SPACE, F1 OR ✕ / A TO PLAY" : "PRESS SPACE, RETURN OR F1 TO PLAY"
            b.text(prompt, x: Self.picW * 0.5, y: 266, size: 18, style: .mono, align: .center, color: Self.bbcYellow)
        }
        b.text("F5 HI-SCORES   ·   F6 CONTROLS   ·   F7 BRIEFING   ·   F8 CONTROL", x: Self.picW * 0.5, y: 170, size: 13, style: .mono, align: .center, color: Self.bbcWhite)
        b.text("AUTHENTIC 1982 BBC MICRO MODE 1 EDITION", x: Self.picW * 0.5, y: 138, size: 12, style: .mono, align: .center, color: Self.bbcMuted)
    }

    private func drawPanelBox(x: Float, y: Float, w: Float, h: Float, title: String, into b: inout SpriteBatch) {
        b.rect(x: x, y: y, w: w, h: h, color: Self.bbcPanelBg)
        b.rect(x: x, y: y, w: w, h: 2, color: Self.bbcPanelEdge)
        b.rect(x: x, y: y + h - 2, w: w, h: 2, color: Self.bbcPanelEdge)
        b.rect(x: x, y: y, w: 2, h: h, color: Self.bbcPanelEdge)
        b.rect(x: x + w - 2, y: y, w: 2, h: h, color: Self.bbcPanelEdge)
        b.text(title, x: Self.picW * 0.5, y: y + h - 48, size: 26, style: .mono, align: .center, color: Self.bbcYellow)
        b.rect(x: x + 36, y: y + h - 62, w: w - 72, h: 2, color: Self.bbcCyan)
    }

    private func drawHighScoresOverlay(into b: inout SpriteBatch) {
        drawPanelBox(x: 192, y: 112, w: 640, h: 520, title: "METEORS HALL OF FAME", into: &b)
        var y: Float = 532
        for (idx, e) in game.highScores.entries.enumerated() {
            let rowColor = idx == 0 ? Self.bbcYellow : Self.bbcWhite
            b.text(String(format: "%2d.", idx + 1), x: 248, y: y, size: 16, style: .mono, align: .left, color: Self.bbcCyan)
            b.text(String(format: "%06d", e.score), x: 312, y: y, size: 16, style: .mono, align: .left, color: rowColor)
            b.text("S\(e.sheet)", x: 422, y: y, size: 14, style: .mono, align: .left, color: Self.bbcMuted)
            b.text(e.name, x: 486, y: y, size: 16, style: .mono, align: .left, color: rowColor)
            y -= 36
        }
        b.text("PRESS F5, ESC OR ○ / B TO RETURN", x: Self.picW * 0.5, y: 136, size: 13, style: .mono, align: .center, color: Self.bbcCyan)
    }

    private func drawControlsOverlay(into b: inout SpriteBatch) {
        drawPanelBox(x: 122, y: 108, w: 780, h: 528, title: "CONTROLS", into: &b)
        b.text("ACTIVE: \(controllerSession.statusText(showNoController: true))", x: Self.picW * 0.5, y: 542, size: 14, style: .mono, align: .center, color: Self.bbcGreen)

        let rows: [(String, String, String)] = [
            ("ROTATE LEFT", "← / A / Z / CAPS LOCK", "LEFT STICK / D-PAD ←"),
            ("ROTATE RIGHT", "→ / D / X / CTRL", "LEFT STICK / D-PAD →"),
            ("THRUST", "↑ / W / SHIFT", "R2 / RT / STICK UP"),
            ("FIRE", "SPACE / RETURN / J", "✕ / A OR R1 / RB"),
            ("HYPERSPACE", "H / ↓ / S / TAB", "□ / X, L1 / LB, L2 / LT"),
            ("PAUSE / RESUME", "F2 / P / ESC", "OPTIONS / MENU"),
            ("SOUND ON/OFF", "F3", "—"),
            ("CONTROL MODE", "F8 (TITLE / PAUSED)", "—"),
            ("END GAME", "F11", "—"),
        ]
        b.text("ACTION", x: 160, y: 500, size: 13, style: .mono, align: .left, color: Self.bbcCyan)
        b.text("KEYBOARD", x: 380, y: 500, size: 13, style: .mono, align: .left, color: Self.bbcCyan)
        b.text("CONTROLLER (F8)", x: 650, y: 500, size: 13, style: .mono, align: .left, color: Self.bbcCyan)

        var y: Float = 464
        for (action, keys, pad) in rows {
            b.text(action, x: 160, y: y, size: 14, style: .mono, align: .left, color: Self.bbcYellow)
            b.text(keys, x: 380, y: y, size: 14, style: .mono, align: .left, color: Self.bbcWhite)
            b.text(pad, x: 650, y: y, size: 14, style: .mono, align: .left, color: Self.bbcWhite)
            y -= 34
        }
        b.text("PRESS F6, ESC OR ○ / B TO RETURN", x: Self.picW * 0.5, y: 134, size: 13, style: .mono, align: .center, color: Self.bbcCyan)
    }

    private func drawBriefingOverlay(into b: inout SpriteBatch) {
        drawPanelBox(x: 132, y: 112, w: 760, h: 520, title: "BRIEFING & SCORING", into: &b)
        let lines: [(String, RGBA)] = [
            ("BLAST ALL METEORS TO CLEAR EACH SHEET.", Self.bbcWhite),
            ("LARGE METEOR   ................................  20 PTS", Self.bbcCyan),
            ("MEDIUM METEOR  ................................  50 PTS", Self.bbcCyan),
            ("SMALL METEOR   ...............................  100 PTS", Self.bbcCyan),
            ("LARGE SAUCER (RED)  ..........................  200 PTS", Self.bbcRed),
            ("SMALL SAUCER (MAGENTA, AIMED)  .............  1,000 PTS", Self.bbcMagenta),
            (" ", Self.bbcWhite),
            ("EXTRA SHIP EVERY 10,000 POINTS.", Self.bbcYellow),
            ("LARGE METEORS SPLIT INTO 2 MEDIUM, THEN 2 SMALL.", Self.bbcWhite),
            ("HYPERSPACE ESCAPES DANGER — BUT ~15.6% RISK OF", Self.bbcWhite),
            ("DESTROYING YOUR SHIP ON RE-ENTRY!", Self.bbcRed),
            ("WAVE SPEED RISES EVERY SHEET; MAX 4 SHOTS AT ONCE.", Self.bbcWhite),
        ]
        var y: Float = 528
        for (txt, col) in lines {
            b.text(txt, x: 184, y: y, size: 15, style: .mono, align: .left, color: col)
            y -= 30
        }
        b.text("PRESS F7, ESC OR ○ / B TO RETURN", x: Self.picW * 0.5, y: 138, size: 13, style: .mono, align: .center, color: Self.bbcCyan)
    }

    private func drawPausedOverlay(into b: inout SpriteBatch) {
        drawPanelBox(x: 252, y: 278, w: 520, h: 224, title: "PAUSED", into: &b)
        var msg = "F1 / F2 / P / ✕ TO RESUME   ·   F11 END GAME"
        switch controllerSession.pauseBanner {
        case .disconnected:
            msg = "CONTROLLER DISCONNECTED — RECONNECT OR USE KEYS"
        case .reconnected:
            msg = "CONTROLLER RECONNECTED — PRESS ✕ / A TO RESUME"
        case .none:
            break
        }
        b.text(msg, x: Self.picW * 0.5, y: 382, size: 13, style: .mono, align: .center, color: Self.bbcYellow)
        b.text(controllerSession.statusText(showNoController: true), x: Self.picW * 0.5, y: 332, size: 14, style: .mono, align: .center, color: Self.bbcGreen)
    }

    private func drawHighScoreEntryOverlay(into b: inout SpriteBatch) {
        drawPanelBox(x: 212, y: 250, w: 600, h: 268, title: "CONGRATULATIONS!", into: &b)
        b.text("SCORE: \(String(format: "%06d", game.score))   ·   SHEET \(game.sheet)", x: Self.picW * 0.5, y: 422, size: 18, style: .mono, align: .center, color: Self.bbcCyan)
        b.text("PLEASE ENTER YOUR NAME:", x: Self.picW * 0.5, y: 378, size: 15, style: .mono, align: .center, color: Self.bbcWhite)
        let cursor = Int(animTime * 2.5) % 2 == 0 ? "_" : " "
        b.rect(x: 312, y: 316, w: 400, h: 42, color: color(0.06, 0.10, 0.18))
        b.rect(x: 312, y: 316, w: 400, h: 2, color: Self.bbcYellow)
        b.text(entryName + cursor, x: Self.picW * 0.5, y: 328, size: 22, style: .mono, align: .center, color: Self.bbcYellow)
        b.text("PRESS RETURN TO SAVE", x: Self.picW * 0.5, y: 274, size: 13, style: .mono, align: .center, color: Self.bbcCyan)
    }
}
