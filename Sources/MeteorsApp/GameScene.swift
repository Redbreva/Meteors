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

    // Authentic BBC Micro MODE 1 palette
    static let bbcRed = color(1.0, 0.14, 0.14)
    static let bbcMagenta = color(1.0, 0.12, 0.96)
    static let bbcCyan = color(0.0, 0.98, 1.0)
    static let bbcYellow = color(1.0, 0.98, 0.10)
    static let bbcWhite = color(0.94, 0.96, 1.0)
    static let bbcMuted = color(0.58, 0.66, 0.78)
    static let bbcPanelBg = color(0.025, 0.045, 0.11, 0.88)
    static let bbcPanelEdge = color(0.0, 0.78, 0.98, 0.88)
    static let bbcGreen = color(0.25, 1.0, 0.45)

    // Playfield rect inside 1024×768 picture (exact 4:3 matching 320×240)
    static let fieldW: Float = 928
    static let fieldH: Float = 696
    static let fieldX: Float = (picW - fieldW) * 0.5
    static let fieldY: Float = bottomBand + ((picH - topBand - bottomBand) - fieldH) * 0.5
    static let pxScale: Float = fieldW / Float(MeteorsGame.width)

    weak var host: GameSceneHost?
    let renderer: Renderer
    let audio: AudioEngine
    let input: InputManager
    let game: MeteorsGame
    let vfx = VFXEngine()
    var controllerSession: BBCControllerSession { input.controllerSession }

    var displayMode: DisplayMode = .micro {
        didSet {
            audio.hiResMode = (displayMode == .modern)
            UserDefaults.standard.set(displayMode.rawValue, forKey: "displayMode")
        }
    }

    var hostViewSize: CGSize = FrameLayout.logical
    var stripRect: CGRect = FrameLayout.fit(FrameLayout.logical).strip
    var stripHover: Int?
    var animTime: Float = 0
    var entryName: String = ""

    private var prevPausePressed = false
    private var prevStartPressed = false
    private var prevBackPressed = false
    private var lastMeteorCenters: [Int: (Double, Double)] = [:]
    private var lastSaucerPos: (Double, Double, Bool)?
    private var lastShipPos: (Double, Double) = (160, 128)

    init(renderer: Renderer, audio: AudioEngine, input: InputManager, game: MeteorsGame = MeteorsGame()) {
        self.renderer = renderer
        self.audio = audio
        self.input = input
        self.game = game

        if let saved = UserDefaults.standard.object(forKey: "displayMode") as? Int,
           let mode = DisplayMode(rawValue: saved) {
            self.displayMode = mode
        } else {
            self.displayMode = .micro   // Classic the first time the game is run
        }
        audio.hiResMode = (self.displayMode == .modern)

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

    func toScreen(_ x: Double, _ y: Double) -> (Float, Float) {
        (Self.fieldX + Float(x) * Self.pxScale, Self.fieldY + Float(y) * Self.pxScale)
    }

    func pauseIfPlaying() {
        if game.mode == .playing {
            game.togglePause()
            audio.setThrust(false)
            audio.play(.stopSaucer)
        }
    }

    func handleConfirm() {
        if game.mode != .playing { input.dropStartKeys() }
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
        vfx.reset()
        game.startNewGame()
        input.controllerMonitor.syncStandardEdges()
    }

    func pressKey(_ f: Int) {
        switch f {
        case 1:
            if game.mode == .title {
                startNewGame()
            } else if game.mode == .paused {
                game.togglePause()
                controllerSession.clearPauseBanner()
            }
        case 2:
            if game.mode == .playing || game.mode == .paused {
                game.togglePause()
                audio.setThrust(false)
                if game.mode == .playing { controllerSession.clearPauseBanner() }
            }
        case 3:
            audio.enabled.toggle()
        case 4:
            if displayMode == .modern {
                audio.musicEnabled.toggle()
            }
        case 5:
            if game.mode == .title {
                game.subPage = (game.subPage == .highScores) ? .none : .highScores
            }
        case 6:
            if game.mode == .title {
                game.subPage = (game.subPage == .controls) ? .none : .controls
            }
        case 7:
            if game.mode == .title {
                game.subPage = (game.subPage == .briefing) ? .none : .briefing
            }
        case 8:
            if game.mode == .title || game.mode == .paused {
                _ = controllerSession.cycleMode()
            }
        case 10:
            host?.toggleFullScreen()
        case 11:
            if game.mode == .playing || game.mode == .paused || game.mode == .gameOver {
                controllerSession.clearPauseBanner()
                audio.silenceAll()
                vfx.reset()
                game.endGameToTitle()
                input.textEntryActive = false
            }
        case 12:
            displayMode = (displayMode == .modern) ? .micro : .modern
            if let s = game.saucer {
                audio.play(s.kind == .small ? .smallSaucerHum : .largeSaucerHum)
            }
        default:
            break
        }
    }

    func stripKeys() -> [StripKey] {
        let isHiRes = (displayMode == .modern)
        let isTitle = game.mode == .title
        let isPlaying = game.mode == .playing
        let isPaused = game.mode == .paused
        let f1Label = isPaused ? "RESUME" : (isPlaying ? "PLAYING" : "PLAY")
        let f1State: StripKey.State = isPlaying ? .on : ((isTitle || isPaused) ? .normal : .dim)
        let f2State: StripKey.State = isPaused ? .on : (isPlaying ? .normal : .dim)
        let f3State: StripKey.State = audio.enabled ? .on : .normal
        let f4State: StripKey.State = isHiRes ? (audio.musicEnabled ? .on : .normal) : .dim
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
            StripKey(label: "F4", title: "MUSIC", status: audio.musicEnabled ? "ON" : "OFF", state: f4State),
            StripKey(label: "F5", title: "HI-SCORES", state: f5State),
            StripKey(label: "F6", title: "CONTROLS", state: f6State),
            StripKey(label: "F7", title: "BRIEFING", state: f7State),
            StripKey(label: "F8", title: "CONTROL", status: controllerSession.mode.title, state: f8State),
            StripKey.unused(9),
            StripKey(label: "F10", title: "FULLSCRN", state: .normal),
            StripKey.endGame(isActiveGame: isPlaying || isPaused, state: f11State),
            StripKey(label: "F12", title: "HI-RES", status: isHiRes ? "ON" : "BBC", state: isHiRes ? .on : .normal),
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

        if let pad = input.controllerMonitor.extendedGamepad {
            let startNow = pad.buttonA.isPressed
            let backNow = pad.buttonB.isPressed
            let pauseNow = pad.buttonMenu.isPressed || (pad.buttonOptions?.isPressed ?? false)

            if pauseNow && !prevPausePressed {
                if game.mode == .playing || game.mode == .paused { pressKey(2) }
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

        // Snapshot positions before tick to trigger accurate Hi-Res VFX explosions
        let prevMeteors = Dictionary(uniqueKeysWithValues: game.meteors.map { ($0.id, ($0.x, $0.y)) })
        let prevSaucer = game.saucer.map { ($0.x, $0.y, $0.kind == .small) }
        if game.ship.active { lastShipPos = (game.ship.x, game.ship.y) }
        let shipWasActive = game.ship.active

        let currentIn = input.currentInput()
        game.update(dt: dt, input: currentIn)

        let curMeteorIDs = Set(game.meteors.map(\.id))
        var latestExplosionPos: (Float, Float)?
        for (id, pos) in prevMeteors where !curMeteorIDs.contains(id) {
            let (px, py) = toScreen(pos.0, pos.1)
            latestExplosionPos = (px, py)
            if displayMode == .modern {
                vfx.spawnExplosion(x: px, y: py, style: .meteor(18))
            }
        }
        if let ps = prevSaucer, game.saucer == nil && game.mode == .playing {
            let (px, py) = toScreen(ps.0, ps.1)
            latestExplosionPos = (px, py)
            if displayMode == .modern {
                vfx.spawnExplosion(x: px, y: py, style: .saucer(small: ps.2))
            }
        }
        lastMeteorCenters = prevMeteors
        lastSaucerPos = prevSaucer

        let events = game.drainEvents()
        for h in events.haptics {
            input.playHaptic(h)
            if displayMode == .modern {
                switch h {
                case .shipExplode:
                    if shipWasActive || !game.ship.active {
                        let (sx, sy) = toScreen(lastShipPos.0, lastShipPos.1)
                        vfx.spawnExplosion(x: sx, y: sy, style: .ship)
                    }
                case .hyperspace:
                    let (sx, sy) = toScreen(game.ship.x, game.ship.y)
                    vfx.spawnExplosion(x: sx, y: sy, style: .hyperspace)
                default:
                    break
                }
            }
        }

        for s in events.sounds {
            var pan: Float = 0
            if let ep = latestExplosionPos, (s == .meteorExplode || s == .shipExplode) {
                pan = ((ep.0 / Self.picW) * 2.0 - 1.0) * 0.72
            } else if s == .fire && game.ship.active {
                pan = ((Float(game.ship.x) / Float(MeteorsGame.width)) * 2.0 - 1.0) * 0.6
            } else if s == .saucerFire, let sc = game.saucer {
                pan = ((Float(sc.x) / Float(MeteorsGame.width)) * 2.0 - 1.0) * 0.75
            }
            audio.play(s, pan: pan)
        }
        if let sc = game.saucer {
            audio.setSaucerPan(((Float(sc.x) / Float(MeteorsGame.width)) * 2.0 - 1.0) * 0.72)
        }

        audio.musicPlayingState = (game.mode == .paused) ? 2 : (game.mode == .playing ? 1 : 0)
        audio.setThrust(game.mode == .playing && game.ship.active && game.ship.hyperspaceTimer == 0 && currentIn.thrust)
        input.updateLightBar(mode: game.mode, lives: game.lives, saucerActive: game.isSaucerActive)

        if displayMode == .modern && game.mode != .paused {
            vfx.update(dt: Float(dt), game: game, toScreen: toScreen)
        }

        buildFrame(into: frame)
    }

    func buildFrame(into frame: FrameData) {
        frame.reset()
        frame.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)

        var world = SpriteBatch(atlas: renderer.atlas)
        var additive = SpriteBatch(atlas: renderer.atlas)
        var hud = SpriteBatch(atlas: renderer.atlas)
        var hudSprites = SpriteBatch(atlas: renderer.atlas)

        let isHiRes = (displayMode == .modern)

        if isHiRes {
            // ---------------- 2027 Hi-Res HDR Pipeline ----------------
            var bd = BackdropUniforms()
            let saucerAlert: Float = (game.saucer == nil) ? 0 : (game.saucer?.kind == .small ? 2 : 1)
            let lastShip: Float = (game.mode == .playing && game.lives == 0) ? 1 : 0
            bd.params = SIMD4<Float>(animTime, Float(max(0, game.sheet - 1) % 4), saucerAlert, lastShip)
            bd.res = SIMD4<Float>(Self.picW, Self.picH, Self.bottomBand, Self.topBand)

            var li = 0
            if game.ship.active && game.ship.hyperspaceTimer == 0 {
                let (sx, sy) = toScreen(game.ship.x, game.ship.y)
                bd.setLight(li, pos: SIMD4(sx, sy, game.ship.thrusting ? 105 : 75, 1),
                            col: game.ship.thrusting ? SIMD4(0.14, 0.52, 0.85, 1) : SIMD4(0.16, 0.30, 0.58, 1))
                li += 1
            }
            if let sc = game.saucer {
                let (ux, uy) = toScreen(sc.x, sc.y)
                bd.setLight(li, pos: SIMD4(ux, uy, 110, 1),
                            col: sc.kind == .small ? SIMD4(0.85, 0.12, 0.72, 1) : SIMD4(0.82, 0.16, 0.10, 1))
                li += 1
            }
            for b in game.bullets.prefix(4) where li < 7 {
                let (bx, by) = toScreen(b.x, b.y)
                bd.setLight(li, pos: SIMD4(bx, by, 44, 1),
                            col: b.fromSaucer ? SIMD4(0.75, 0.12, 0.55, 1) : SIMD4(0.82, 0.42, 0.10, 1))
                li += 1
            }
            if let r = vfx.rings.first, li < 8 {
                bd.setLight(li, pos: SIMD4(r.x, r.y, r.endRadius * 1.15, 1),
                            col: SIMD4(r.col.x * 0.55, r.col.y * 0.55, r.col.z * 0.55, 1))
            }
            frame.backdrop = bd

            // Meteors (3D shaded sunlit asteroids with slow spin)
            for m in game.meteors {
                let (mx, my) = toScreen(m.x, m.y)
                let sizePx: Float
                switch m.size {
                case .large: sizePx = 104
                case .medium: sizePx = 62
                case .small: sizePx = 36
                }
                let variant = abs(m.id) % 4
                let spinDir: Float = (m.id % 2 == 0) ? 1 : -1
                let rot = animTime * (0.18 + Float(m.id % 5) * 0.08) * spinDir + Float(m.id) * 0.9
                world.sprite("hires_rock_\(variant)", x: mx, y: my, w: sizePx, h: sizePx, rotation: rot,
                             color: color(1, 1, 1, 1, intensity: 1.06))
            }

            // Saucer (crimson dreadnought or obsidian-magenta interceptor)
            if let s = game.saucer {
                let (sx, sy) = toScreen(s.x, s.y)
                if s.kind == .small {
                    world.sprite("hires_saucer_small", x: sx, y: sy, w: 68, h: 42, color: color(1, 1, 1, 1, intensity: 1.2))
                    additive.sprite("dot", x: sx, y: sy, w: 120, h: 70, color: glow(color(1, 0.14, 0.85), 0.42))
                } else {
                    world.sprite("hires_saucer_large", x: sx, y: sy, w: 102, h: 58, color: color(1, 1, 1, 1, intensity: 1.15))
                    additive.sprite("dot", x: sx, y: sy, w: 150, h: 86, color: glow(color(1, 0.22, 0.12), 0.36))
                }
            }

            // Ship (continuous 64-step rotation, brushed titanium delta starfighter)
            if game.ship.active && game.ship.hyperspaceTimer == 0 {
                let (sx, sy) = toScreen(game.ship.x, game.ship.y)
                let rot = Float(game.ship.shipShape) * (.pi / 32.0)
                let spriteName = game.ship.thrusting ? "hires_ship_thrust" : "hires_ship"
                world.sprite(spriteName, x: sx, y: sy, w: 66, h: 66, rotation: rot, color: color(1, 1, 1, 1, intensity: 1.18))
                additive.sprite("dot", x: sx, y: sy, w: 80, h: 80, color: glow(color(0.28, 0.86, 1.0), game.ship.thrusting ? 0.38 : 0.16))
            }

            // Plasma bolts
            for b in game.bullets {
                let (bx, by) = toScreen(b.x, b.y)
                let name = b.fromSaucer ? "hires_bolt_saucer" : "hires_bolt_player"
                additive.sprite(name, x: bx, y: by, w: 22, h: 22, color: color(1, 1, 1, 1, intensity: 1.55))
            }

            // Metallic debris fragments
            for d in game.debris {
                let (dx, dy) = toScreen(d.x, d.y)
                let idx = max(0, min(4, d.shapeID - 37))
                world.sprite("hires_debris_\(idx)", x: dx, y: dy, w: 28, h: 28, rotation: animTime * 3.8 + Float(idx),
                             color: color(1, 1, 1, min(1, Float(d.life) / 20.0), intensity: 1.25))
            }

            // VFX particles & expanding shockwave rings
            vfx.draw(into: &additive)

            // Composite shake & flash
            let so = vfx.shakeOffset(time: animTime)
            frame.composite.shake = SIMD4(so.x, so.y, 0.34, 0.42)
            frame.soft = game.mode == .title
            frame.composite.flash = SIMD4(vfx.flashRGB.x, vfx.flashRGB.y, vfx.flashRGB.z, vfx.flashAlpha)
        } else {
            // ---------------- Authentic 1982 BBC Micro MODE 1 Path ----------------
            world.rect(x: Self.fieldX - 2, y: Self.fieldY - 2, w: Self.fieldW + 4, h: Self.fieldH + 4, color: color(0.14, 0.18, 0.28))
            world.rect(x: Self.fieldX, y: Self.fieldY, w: Self.fieldW, h: Self.fieldH, color: color(0.0, 0.0, 0.0))

            let bulletCol = game.activeBulletPaletteIsMagenta ? Self.bbcMagenta : Self.bbcRed
            for m in game.meteors {
                drawBBCShape(m.size.shapeID, x: m.x, y: m.y, tint: Self.bbcCyan, into: &world)
            }
            if let s = game.saucer {
                drawBBCShape(s.kind.shapeID, x: s.x, y: s.y, tint: s.kind == .small ? Self.bbcMagenta : Self.bbcRed, into: &world)
            }
            for b in game.bullets {
                drawBBCShape(35, x: b.x, y: b.y, tint: bulletCol, into: &world)
            }
            if game.ship.active && game.ship.hyperspaceTimer == 0 {
                drawBBCShape(game.ship.shapeID, x: game.ship.x, y: game.ship.y, tint: Self.bbcYellow, into: &world)
                if game.ship.thrusting && Int(animTime * 32) % 2 == 0 {
                    let theta = Double.pi * Double(game.ship.shapeID) / 16.0
                    let (px, py) = toScreen(game.ship.x + sin(theta) * 8.0, game.ship.y - cos(theta) * 8.0)
                    world.rect(x: px - 2.5, y: py - 2.5, w: 5, h: 5, color: Self.bbcRed)
                }
            }
            for d in game.debris {
                drawBBCShape(d.shapeID, x: d.x, y: d.y, tint: Self.bbcYellow, into: &world)
            }
            for e in game.explosions {
                let age = Float(10 - e.ticksRemaining)
                for dot in e.dots where e.ticksRemaining <= dot.startTick {
                    let dist = (age + 1.0) * 1.9
                    let (ex, ey) = toScreen(e.x + dot.dx * Double(dist), e.y + dot.dy * Double(dist))
                    if ex >= Self.fieldX && ex <= Self.fieldX + Self.fieldW && ey >= Self.fieldY && ey <= Self.fieldY + Self.fieldH {
                        world.rect(x: ex - 1.5, y: ey - 1.5, w: 3, h: 3, color: Self.bbcYellow)
                    }
                }
            }
        }

        // ---------------- Top & Bottom HUD Bars ----------------
        let barBg = isHiRes ? color(0.02, 0.04, 0.09, 0.72) : color(0.0, 0.0, 0.0, 0.92)
        let barLine = isHiRes ? color(0.0, 0.76, 0.98, 0.65) : color(0.18, 0.24, 0.36)

        hud.rect(x: 0, y: Self.picH - Self.topBand, w: Self.picW, h: Self.topBand, color: barBg)
        hud.rect(x: 0, y: Self.picH - Self.topBand, w: Self.picW, h: 1.5, color: barLine)
        hud.text("SCORE", x: 32, y: Self.picH - 22, size: 13, style: .mono, align: .left, color: Self.bbcCyan)
        hud.text(String(format: "%06d", game.score), x: 96, y: Self.picH - 22, size: 20, style: .mono, align: .left, color: Self.bbcYellow)
        hud.text("HIGH", x: Self.picW * 0.5 - 66, y: Self.picH - 22, size: 13, style: .mono, align: .right, color: Self.bbcCyan)
        hud.text(String(format: "%06d", game.highScore), x: Self.picW * 0.5 - 52, y: Self.picH - 22, size: 20, style: .mono, align: .left, color: Self.bbcYellow)
        hud.text("SHEET", x: Self.picW - 96, y: Self.picH - 22, size: 13, style: .mono, align: .right, color: Self.bbcCyan)
        hud.text(String(format: "%02d", max(1, game.sheet)), x: Self.picW - 32, y: Self.picH - 22, size: 20, style: .mono, align: .right, color: Self.bbcYellow)

        hud.rect(x: 0, y: 0, w: Self.picW, h: Self.bottomBand, color: barBg)
        hud.rect(x: 0, y: Self.bottomBand, w: Self.picW, h: 1.0, color: barLine)
        let displayLives = min(game.lives, 10)
        for i in 0..<displayLives {
            if isHiRes {
                hudSprites.sprite("hires_spare_ship", x: 40 + Float(i) * 26, y: 12, w: 20, h: 20)
            } else {
                hudSprites.sprite("spare_ship", x: 40 + Float(i) * 24, y: 12, w: 16, h: 16, color: Self.bbcYellow)
            }
        }
        let statusCentre: String
        switch game.mode {
        case .title: statusCentre = isHiRes ? "2027 HI-RES HDR  ·  ACORNSOFT 1982" : "ACORNSOFT 1982  ·  BBC MICRO MODE 1"
        case .playing: statusCentre = game.isWaitingForSafeSpawn ? "CLEAR ZONE..." : (isHiRes ? "2027 HI-RES HDR" : "1982 BBC MICRO")
        case .paused: statusCentre = "PAUSED"
        case .gameOver: statusCentre = "GAME OVER"
        case .highScoreEntry: statusCentre = "NEW HIGH SCORE"
        }
        hud.text(statusCentre, x: Self.picW * 0.5, y: 7, size: 12, style: .mono, align: .center, color: Self.bbcCyan)
        hud.text(controllerSession.mode.title, x: Self.picW - 32, y: 7, size: 12, style: .mono, align: .right, color: Self.bbcYellow)

        // Overlays
        switch game.mode {
        case .title:
            switch game.subPage {
            case .none:
                if isHiRes {
                    drawHiResTitleOverlay(into: &hud)
                } else {
                    drawBBCTitleOverlay(into: &hud)
                }
            case .highScores: drawHighScoresOverlay(into: &hud)
            case .controls: drawControlsOverlay(into: &hud)
            case .briefing: drawBriefingOverlay(into: &hud)
            }
        case .paused:
            drawPausedOverlay(into: &hud)
        case .gameOver:
            drawPanelBox(x: 280, y: 332, w: 464, h: 112, title: "GAME OVER", into: &hud)
            hud.text("SCORE \(String(format: "%06d", game.score))", x: Self.picW * 0.5, y: 356, size: 18, style: .mono, align: .center, color: Self.bbcCyan)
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
        frame.worldAdditive = additive.items
        frame.hud = hud.items
        frame.hudSprites = hudSprites.items

        var overlay = SpriteBatch(atlas: renderer.atlas)
        KeyStrip.draw(stripKeys(), into: &overlay, strip: stripRect, hover: stripHover)
        frame.overlay = overlay.items
        frame.overlayXform = SIMD4<Float>(0, 0, 1.0 / Float(max(1, hostViewSize.width)), 1.0 / Float(max(1, hostViewSize.height)))
    }

    private func drawBBCShape(_ id: Int, x: Double, y: Double, tint: RGBA, into batch: inout SpriteBatch) {
        let shape = MeteorsShapesData.shape(id)
        let (cx, cy) = toScreen(x, y)
        batch.sprite("shape_\(id)", x: cx, y: cy, w: Float(shape.width) * Self.pxScale, h: Float(shape.height) * Self.pxScale, color: tint)
    }

    private func drawHiResTitleOverlay(into b: inout SpriteBatch) {
        b.rect(x: 0, y: Self.bottomBand, w: Self.picW, h: Self.picH - Self.topBand - Self.bottomBand, color: RGBA(0, 0, 0, TitleBackdrop.linearFade))
        b.rect(x: 150, y: 644, w: 724, h: 2.5, color: color(0.0, 0.85, 1.0, 0.8))
        b.rect(x: 150, y: 490, w: 724, h: 2.5, color: color(1.0, 0.65, 0.12, 0.8))
        b.glowText("METEORS", x: Self.picW * 0.5, y: 528, size: 112, style: .display, align: .center,
                   color: color(0.95, 0.98, 1.0), glowStrength: 0.9, tracking: 8)
        backedText("2027 HI-RES EDITION   ·   ACORNSOFT (1982) BY NEIL RAINE", y: 460, size: 14, color: Self.bbcCyan, into: &b)
        let bright = Int(animTime * 2.2) % 2 == 0
        backedText(playPrompt, y: 253, size: 20, color: Self.bbcYellow * (bright ? 1 : 0.55), glow: bright ? 0.55 : 0, into: &b)
        drawTopThree(into: &b)
        backedText("F5 HIGH SCORES   ·   F6 CONTROLS   ·   F7 BRIEFING",
                   y: 58, size: 12.5, color: Self.bbcWhite, into: &b)
    }

    /// The best three scores, under the prompt on both title pages.
    private func drawTopThree(into b: inout SpriteBatch) {
        let top = game.highScores.entries.prefix(3), first: Float = 176
        guard !top.isEmpty else { return }
        TitlePanel.rows(into: &b, cx: Self.picW * 0.5, first: first, last: first - Float(top.count - 1) * 26, width: 380,
                        style: .standard(bbc: displayMode != .modern))
        for (i, e) in top.enumerated() {
            let y = first - Float(i) * 26
            b.text("\(i + 1).", x: Self.picW * 0.5 - 166, y: y, size: 18, style: .mono, align: .left, color: Self.bbcCyan)
            b.text(e.name, x: Self.picW * 0.5 - 126, y: y, size: 18, style: .mono, align: .left, color: Self.bbcWhite)
            b.text("\(e.score)", x: Self.picW * 0.5 + 166, y: y, size: 18, style: .mono, align: .right, color: Self.bbcWhite)
        }
    }

    private var playPrompt: String {
        controllerSession.isJoystickActive ? "PRESS SPACE, F1 OR ✕ / A TO PLAY" : "PRESS SPACE, RETURN OR F1 TO PLAY"
    }

    /// A centred line of title text on its own black panel, so the meteors don't run through it: 70% black in
    /// Hi-Res, solid in the BBC picture, whose field is already black.
    private func backedText(_ s: String, y: Float, size: Float, color c: RGBA, glow: Float = 0, into b: inout SpriteBatch) {
        let w = b.textWidth(s, size: size, style: .mono)
        TitlePanel.line(into: &b, cx: Self.picW * 0.5, y: y, width: w, size: size, style: .standard(bbc: displayMode != .modern))
        b.glowText(s, x: Self.picW * 0.5, y: y, size: size, style: .mono, align: .center, color: c, glowStrength: glow)
    }

    private func drawBBCTitleOverlay(into b: inout SpriteBatch) {
        b.rect(x: 132, y: 644, w: 760, h: 4, color: Self.bbcYellow)
        b.rect(x: 132, y: 488, w: 760, h: 4, color: Self.bbcCyan)
        BBCTitle.draw(
            "METEORS", into: &b, cx: Self.picW * 0.5, cy: 568, width: 680, maxPixel: 13,
            rows: [Self.bbcYellow, Self.bbcYellow, Self.bbcCyan, Self.bbcCyan, Self.bbcCyan, Self.bbcRed, Self.bbcRed, Self.bbcYellow]
        )
        backedText("ACORNSOFT (1982)  ·  BY NEIL RAINE", y: 458, size: 15, color: Self.bbcCyan, into: &b)
        backedText(playPrompt, y: 253, size: 18, color: Int(animTime * 2.2) % 2 == 0 ? Self.bbcYellow : RGBA(0, 0, 0, 0), into: &b)
        drawTopThree(into: &b)
        backedText("F5 HIGH SCORES   ·   F6 CONTROLS   ·   F7 BRIEFING", y: 58, size: 13, color: Self.bbcWhite, into: &b)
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
        drawPanelBox(x: 122, y: 100, w: 780, h: 544, title: "CONTROLS", into: &b)
        b.text("ACTIVE: \(controllerSession.statusText(showNoController: true))", x: Self.picW * 0.5, y: 550, size: 14, style: .mono, align: .center, color: Self.bbcGreen)

        let rows: [(String, String, String)] = [
            ("ROTATE LEFT", "← / A / Z / CAPS LOCK", "LEFT STICK / D-PAD ←"),
            ("ROTATE RIGHT", "→ / D / X / CTRL", "LEFT STICK / D-PAD →"),
            ("THRUST", "↑ / W / SHIFT", "L2 / LT OR R2 / RT"),
            ("FIRE", "SPACE / RETURN / J", "✕ / A OR R1 / RB"),
            ("HYPERSPACE", "H / ↓ / S / TAB", "□ / X OR L1 / LB"),
            ("PAUSE / RESUME", "F2 / P / ESC", "OPTIONS / MENU"),
            ("SOUND / MUSIC", "F3 (SFX)  ·  F4 (MUSIC)", "—"),
            ("DISPLAY MODE", "F12 OR G (HI-RES / BBC)", "—"),
            ("CONTROL MODE", "F8 (TITLE / PAUSED)", "—"),
            ("END GAME", "F11", "—"),
        ]
        b.text("ACTION", x: 160, y: 510, size: 13, style: .mono, align: .left, color: Self.bbcCyan)
        b.text("KEYBOARD", x: 380, y: 510, size: 13, style: .mono, align: .left, color: Self.bbcCyan)
        b.text("CONTROLLER (F8)", x: 650, y: 510, size: 13, style: .mono, align: .left, color: Self.bbcCyan)

        var y: Float = 474
        for (action, keys, pad) in rows {
            b.text(action, x: 160, y: y, size: 13.5, style: .mono, align: .left, color: Self.bbcYellow)
            b.text(keys, x: 380, y: y, size: 13.5, style: .mono, align: .left, color: Self.bbcWhite)
            b.text(pad, x: 650, y: y, size: 13.5, style: .mono, align: .left, color: Self.bbcWhite)
            y -= 32
        }
        b.text("PRESS F6, ESC OR ○ / B TO RETURN", x: Self.picW * 0.5, y: 126, size: 13, style: .mono, align: .center, color: Self.bbcCyan)
    }

    private func drawBriefingOverlay(into b: inout SpriteBatch) {
        drawPanelBox(x: 132, y: 112, w: 760, h: 520, title: "BRIEFING & SCORING", into: &b)
        let lines: [(String, RGBA)] = [
            ("BLAST ALL METEORS TO CLEAR EACH SHEET.", Self.bbcWhite),
            ("LARGE METEOR   ................................  20 PTS", Self.bbcCyan),
            ("MEDIUM METEOR  ................................  50 PTS", Self.bbcCyan),
            ("SMALL METEOR   ...............................  100 PTS", Self.bbcCyan),
            ("LARGE SAUCER (CRIMSON)  ......................  200 PTS", Self.bbcRed),
            ("SMALL SAUCER (MAGENTA, AIMED)  .............  1,000 PTS", Self.bbcMagenta),
            (" ", Self.bbcWhite),
            ("EXTRA SHIP EVERY 10,000 POINTS.", Self.bbcYellow),
            ("LARGE METEORS SPLIT INTO 2 MEDIUM, THEN 2 SMALL.", Self.bbcWhite),
            ("HYPERSPACE ESCAPES DANGER — BUT ~15.6% RISK OF", Self.bbcWhite),
            ("DESTROYING YOUR SHIP ON RE-ENTRY!", Self.bbcRed),
            ("PRESS F12 (OR G) ANYTIME: 2027 HI-RES / 1982 BBC.", Self.bbcCyan),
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
