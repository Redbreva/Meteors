import Foundation

/// Faithful 50 Hz fixed-step simulation of Acornsoft Meteors (1982) by Neil Raine,
/// derived from the original 6502 source (`Srce6502/MetSrc` & `MetSrc2` / `SRCEI`).
public final class MeteorsGame: @unchecked Sendable {
    // Logical playfield: BBC MODE 1 (320×240 below 2 text rows, Y-up, clean toroidal wrap)
    public static let width: Double = 320
    public static let height: Double = 240
    public static let tickRate: Double = 50.0
    public static let tickDuration: Double = 1.0 / 50.0

    // Physics constants matching `MetSrc` / `SRCEI`
    public static let maxPlayerBullets = 4
    public static let playerBulletLife = 50
    public static let saucerBulletLife = 40
    public static let hyperspaceDelay = 30
    public static let hyperspaceDieProbNumerator = 40 // out of 256 (~15.6%)
    public static let accFreq = 8
    public static let extraShipThreshold = 10_000
    public static let newSheetDelayTicks = 70
    public static let shipDeathTicks = 100
    public static let maxExplosions = 6
    public static let maxVelocityParam = 9

    // Safe spawn zone matching `waitspace` (scaled `xhi ∈ [50, 90)` × 2 -> `[100, 180)`, `yhi ∈ [85, 148)`)
    public static let safeSpawnMinX: Double = 100
    public static let safeSpawnMaxX: Double = 180
    public static let safeSpawnMinY: Double = 85
    public static let safeSpawnMaxY: Double = 148

    // Round-robin scale from original `numcyc = 8` over `25` object slots
    private static let rockTickScale: Double = 8.0 / 25.0
    private static let fixedToPx: Double = 2.0 / 256.0
    private static let bulletR: Double = 350.0

    // Precomputed 32-angle vectors (`SRCEI` lines 3700-4500)
    private static let bulletVX: [Double] = (0..<32).map { i in
        let theta = Double.pi * Double(i) / 16.0
        return (-2.0 * bulletR * sin(theta)) / 256.0
    }
    private static let bulletVY: [Double] = (0..<32).map { i in
        let theta = Double.pi * Double(i) / 16.0
        return (2.0 * bulletR * cos(theta)) / 256.0
    }
    private static let accelX: [Double] = bulletVX.map { $0 / 50.0 }
    private static let accelY: [Double] = bulletVY.map { $0 / 50.0 }

    // Explosion ray specs (`MetSrc` / `SRCEI` lines 3200-3600)
    private static let expDirs: [(Double, Double)] = [
        (-1, -1), (1, -1), (-1, 1), (1, 1),
        (0, -1), (0, 1), (-1, 0), (1, 0),
    ]
    private static let expLimTime: [Int] = [6, 6, 6, 6, 9, 9, 9, 9]

    // Debris vectors matching `SRCEI` lines 5300-5500 (`exv, eyv, egflags`)
    private static let debrisSpecs: [(shapeID: Int, vx: Double, vy: Double, life: Int)] = [
        (37, -40, -8, 70),
        (38, -50, 60, 60),
        (39, 40, 48, 70),
        (40, 50, -10, 65),
        (41, 0, -60, 80),
    ]

    // Public observable game state
    public var mode: GameMode = .title
    public var subPage: SubPage = .none
    public var score: Int = 0
    public var highScore: Int
    public var sheet: Int = 1
    public var lives: Int = 3
    public var velocityParam: Int = 3
    public var ship = ShipState()
    public var meteors: [MeteorState] = []
    public var bullets: [BulletState] = []
    public var saucer: SaucerState?
    public var debris: [DebrisState] = []
    public var explosions: [ExplosionBurst] = []
    public var soundEvents: [SoundEvent] = []
    public var hapticEvents: [HapticEvent] = []

    public var isDemo: Bool { mode == .title || mode == .gameOver || mode == .highScoreEntry }
    public var isSaucerActive: Bool { saucer != nil }
    public var isWaitingForSafeSpawn: Bool { mode == .playing && !ship.active && deathTimer == 0 && lives > 0 }
    public var activeBulletPaletteIsMagenta: Bool { saucer?.kind == .small }

    // Internal timers & counters
    private var rngState: UInt32
    private var nextMeteorID = 1
    private var dragCounter = accFreq
    private var prevFire = false
    private var prevHyperspace = false
    private var nextExtraShipScore = extraShipThreshold
    private var extraShipBeepCount = 0
    private var extraShipBeepDelay = 0
    private var newSheetTimer = 0
    private var deathTimer = 0
    private var gameOverPauseTimer = 0
    private var saucerCountSpawned = 0
    private var saucerWaitTicks = 0
    private var rockTimeParam = 20
    private var beatTimer = 26
    private var beatDelay = 26
    private var beatCycleTime = 100
    private var beatCycleCount = 100
    private var beatLowNext = true
    private var accumulator: Double = 0
    private var shipJustKilled = false

    public let highScores: MeteorsHighScoreStore

    /// Exposed primarily for deterministic unit tests.
    public var nextHyperspaceRandomRoll: Int?

    public init(highScores: MeteorsHighScoreStore = MeteorsHighScoreStore(), seed: UInt32 = 0x1982_BEEF) {
        self.highScores = highScores
        self.highScore = highScores.highestScore
        self.rngState = seed == 0 ? 1 : seed
        startAttractDemo()
    }

    // MARK: - Deterministic RNG (xorshift32)

    private func randUInt32() -> UInt32 {
        var x = rngState
        x ^= x << 13
        x ^= x >> 17
        x ^= x << 5
        rngState = x
        return x
    }

    private func randByte() -> Int {
        Int(randUInt32() & 0xFF)
    }

    private func randBool() -> Bool {
        (randUInt32() & 1) == 0
    }

    // MARK: - Lifecycle

    public func startAttractDemo() {
        mode = .title
        subPage = .none
        ship = ShipState()
        bullets.removeAll()
        debris.removeAll()
        explosions.removeAll()
        saucer = nil
        meteors.removeAll()
        velocityParam = 4
        sheet = 1
        spawnWaveMeteors(count: 4)
        saucerWaitTicks = 180
        stopSaucerSound()
    }

    public func startNewGame() {
        mode = .playing
        subPage = .none
        score = 0
        highScore = highScores.highestScore
        nextExtraShipScore = Self.extraShipThreshold
        extraShipBeepCount = 0
        extraShipBeepDelay = 0
        sheet = 0
        lives = 3
        velocityParam = 3
        rockTimeParam = 20
        beatCycleTime = 100
        beatCycleCount = 100
        beatTimer = 26
        beatDelay = 26
        beatLowNext = true
        saucerCountSpawned = 0
        saucerWaitTicks = 20
        newSheetTimer = 0
        deathTimer = 0
        gameOverPauseTimer = 0
        dragCounter = Self.accFreq
        prevFire = false
        prevHyperspace = false
        shipJustKilled = false

        bullets.removeAll()
        debris.removeAll()
        explosions.removeAll()
        meteors.removeAll()
        saucer = nil

        spawnNextSheet()
        spawnShipImmediately()
        stopSaucerSound()
    }

    public func endGameToTitle() {
        stopSaucerSound()
        if score > highScore {
            highScore = score
        }
        startAttractDemo()
    }

    public func togglePause() {
        if mode == .playing {
            mode = .paused
            stopSaucerSound()
        } else if mode == .paused {
            mode = .playing
            if let s = saucer {
                soundEvents.append(s.kind == .small ? .smallSaucerHum : .largeSaucerHum)
            }
        }
    }

    public func submitHighScoreName(_ name: String) {
        if highScores.qualifies(score: score) {
            _ = highScores.insert(name: name, score: score, sheet: max(1, sheet))
            highScore = highScores.highestScore
        }
        startAttractDemo()
    }

    public func drainEvents() -> (sounds: [SoundEvent], haptics: [HapticEvent]) {
        let out = (soundEvents, hapticEvents)
        soundEvents.removeAll(keepingCapacity: true)
        hapticEvents.removeAll(keepingCapacity: true)
        return out
    }

    // MARK: - Frame Update

    public func update(dt: Double, input: InputState) {
        guard mode != .paused else { return }
        accumulator += min(0.1, max(0, dt))
        while accumulator >= Self.tickDuration {
            accumulator -= Self.tickDuration
            stepTick(input: input)
        }
    }

    /// Advances the simulation by exactly one 50 Hz tick.
    public func stepTick(input: InputState) {
        guard mode != .paused else { return }

        if mode == .gameOver {
            gameOverPauseTimer -= 1
            stepMeteors()
            stepBullets()
            stepDebris()
            stepExplosions()
            if gameOverPauseTimer <= 0 {
                if highScores.qualifies(score: score) {
                    mode = .highScoreEntry
                } else {
                    startAttractDemo()
                }
            }
            return
        }

        if isDemo {
            stepDemo()
            return
        }

        // Active playing tick
        if deathTimer > 0 {
            deathTimer -= 1
            stepMeteors()
            stepBullets()
            stepDebris()
            stepExplosions()
            stepSaucer(allowSpawn: false)
            if deathTimer == 0 {
                if lives <= 0 {
                    mode = .gameOver
                    gameOverPauseTimer = 100
                    stopSaucerSound()
                } else {
                    shipJustKilled = false
                }
            }
            return
        }

        if !ship.active {
            // Waiting for safe centre (`waitspace`)
            stepMeteors()
            stepBullets()
            stepDebris()
            stepExplosions()
            stepSaucer(allowSpawn: false)
            if isSafeToSpawnShip() {
                spawnShipImmediately()
            }
            return
        }

        stepShip(input: input)
        stepMeteors()
        stepBullets()
        stepDebris()
        stepExplosions()
        stepSaucer(allowSpawn: true)
        checkCollisions()
        stepAudioTimers()

        // New sheet progression
        if meteors.isEmpty && !shipJustKilled {
            if newSheetTimer == 0 {
                newSheetTimer = Self.newSheetDelayTicks
            } else {
                newSheetTimer -= 1
                if newSheetTimer == 0 && saucer == nil {
                    spawnNextSheet()
                }
            }
        } else {
            newSheetTimer = 0
        }
    }

    private func stepDemo() {
        stepMeteors()
        stepExplosions()
        stepBullets()
        if let s = saucer {
            updateSaucerMovement(s, isDemo: true)
        } else {
            saucerWaitTicks -= 1
            if saucerWaitTicks <= 0 {
                spawnSaucer(silent: true)
                saucerWaitTicks = 260
            }
        }
        if meteors.isEmpty {
            spawnWaveMeteors(count: 4)
        }
    }

    // MARK: - Spawning

    public func isSafeToSpawnShip() -> Bool {
        if saucer != nil { return false }
        for m in meteors {
            let x = wrapX(m.x)
            let y = wrapY(m.y)
            if x >= Self.safeSpawnMinX && x < Self.safeSpawnMaxX &&
               y >= Self.safeSpawnMinY && y < Self.safeSpawnMaxY {
                return false
            }
        }
        return true
    }

    private func spawnShipImmediately() {
        lives = max(0, lives - 1)
        ship = ShipState(
            active: true,
            x: 160,
            y: 128,
            vx: 0,
            vy: 0,
            shipShape: 0,
            hyperspaceTimer: 0,
            thrusting: false
        )
        dragCounter = Self.accFreq
        prevFire = false
        prevHyperspace = false
        shipJustKilled = false
    }

    public func spawnNextSheet() {
        sheet += 1
        velocityParam = min(Self.maxVelocityParam, velocityParam + 1)
        rockTimeParam = max(4, rockTimeParam - 1)
        beatCycleTime = max(60, beatCycleTime - 3)
        beatCycleCount = beatCycleTime
        beatTimer = 26
        beatDelay = 26
        beatLowNext = true
        saucerWaitTicks = rockTimeParam * 20

        let count: Int
        if sheet == 1 {
            count = 4
        } else if sheet < 4 {
            count = 5
        } else {
            count = 6
        }
        spawnWaveMeteors(count: count)
    }

    private func spawnWaveMeteors(count: Int) {
        for _ in 0..<count {
            let (vx, vy) = randomMeteorVelocity()
            let spawnTopBot = randBool()
            let x: Double
            let y: Double
            if spawnTopBot {
                x = Double(randByte() % 160) * 2.0
                y = 0
            } else {
                x = 0
                y = Double(randByte() % 240)
            }
            meteors.append(MeteorState(
                id: nextMeteorID,
                size: .large,
                x: x,
                y: y,
                vx: vx,
                vy: vy
            ))
            nextMeteorID += 1
        }
    }

    private func randomMeteorVelocity() -> (Double, Double) {
        func axis() -> Double {
            let mag = 15 + (randByte() % 49) // 15..63 matching `MetSrc`
            let raw = Double(mag * velocityParam) * Self.fixedToPx * Self.rockTickScale
            return randBool() ? raw : -raw
        }
        return (axis(), axis())
    }

    // MARK: - Ship Control & Physics

    private func stepShip(input: InputState) {
        // Hyperspace in progress
        if ship.hyperspaceTimer > 0 {
            ship.hyperspaceTimer -= 1
            if ship.hyperspaceTimer == 0 {
                prevHyperspace = false
                ship.x = Double(randByte() % 160) * 2.0
                ship.y = Double(randByte() % 240)
                ship.vx = 0
                ship.vy = 0
                let roll = nextHyperspaceRandomRoll ?? randByte()
                nextHyperspaceRandomRoll = nil
                if roll < Self.hyperspaceDieProbNumerator {
                    killShip()
                }
            }
            return
        }

        // Trigger hyperspace (edge-triggered)
        if input.hyperspace && !prevHyperspace {
            ship.hyperspaceTimer = Self.hyperspaceDelay
            ship.thrusting = false
            soundEvents.append(.hyperspace)
            hapticEvents.append(.hyperspace)
            prevHyperspace = true
            return
        }
        prevHyperspace = input.hyperspace

        // Rotate (`shipShape` 0..63, shift right 1 for 32 angles)
        if input.rotateLeft {
            ship.shipShape = (ship.shipShape + 1) & 63
        }
        if input.rotateRight {
            ship.shipShape = (ship.shipShape - 1) & 63
        }

        // Fire (edge-triggered, max 4 active player bullets)
        if input.fire && !prevFire {
            firePlayerBullet()
        }
        prevFire = input.fire

        // Thrust (`SRCEI` exact vectors)
        let ang = ship.shapeID
        ship.thrusting = input.thrust
        if input.thrust {
            ship.vx += Self.accelX[ang]
            ship.vy += Self.accelY[ang]
        }

        // Drag every `accfreq = 8` ticks (`vel -= vel / 16`)
        dragCounter -= 1
        if dragCounter <= 0 {
            dragCounter = Self.accFreq
            ship.vx -= ship.vx / 16.0
            ship.vy -= ship.vy / 16.0
        }

        // Move & wrap cleanly
        ship.x = wrapX(ship.x + ship.vx)
        ship.y = wrapY(ship.y + ship.vy)
    }

    public func firePlayerBullet() {
        let playerCount = bullets.reduce(0) { $0 + ($1.fromSaucer ? 0 : 1) }
        guard playerCount < Self.maxPlayerBullets, ship.active, ship.hyperspaceTimer == 0 else { return }
        let ang = ship.shapeID
        let bvx = Self.bulletVX[ang]
        let bvy = Self.bulletVY[ang]
        let bx = wrapX(ship.x + bvx * 4.0)
        let by = wrapY(ship.y + bvy * 4.0)
        bullets.append(BulletState(
            x: bx,
            y: by,
            vx: bvx + ship.vx,
            vy: bvy + ship.vy,
            life: Self.playerBulletLife,
            fromSaucer: false
        ))
        soundEvents.append(.fire)
        hapticEvents.append(.fire)
    }

    // MARK: - Entities

    private func stepMeteors() {
        for i in meteors.indices {
            meteors[i].x = wrapX(meteors[i].x + meteors[i].vx)
            meteors[i].y = wrapY(meteors[i].y + meteors[i].vy)
        }
    }

    private func stepBullets() {
        var kept: [BulletState] = []
        kept.reserveCapacity(bullets.count)
        for var b in bullets {
            b.life -= 1
            if b.life <= 0 { continue }
            b.x = wrapX(b.x + b.vx)
            b.y = wrapY(b.y + b.vy)
            kept.append(b)
        }
        bullets = kept
    }

    private func stepDebris() {
        var kept: [DebrisState] = []
        kept.reserveCapacity(debris.count)
        for var d in debris {
            d.life -= 1
            if d.life <= 0 { continue }
            d.x = wrapX(d.x + d.vx)
            d.y = wrapY(d.y + d.vy)
            kept.append(d)
        }
        debris = kept
    }

    private func stepExplosions() {
        var kept: [ExplosionBurst] = []
        kept.reserveCapacity(explosions.count)
        for var e in explosions {
            e.ticksRemaining -= 1
            if e.ticksRemaining <= 0 { continue }
            kept.append(e)
        }
        explosions = kept
    }

    // MARK: - Saucers

    private func stepSaucer(allowSpawn: Bool) {
        if let s = saucer {
            updateSaucerMovement(s, isDemo: false)
        } else if allowSpawn {
            saucerWaitTicks -= 1
            if saucerWaitTicks <= 0 {
                spawnSaucer(silent: false)
                saucerWaitTicks = rockTimeParam * 20
            }
        }
    }

    public func spawnSaucer(kind forcedKind: SaucerKind? = nil, silent: Bool = false) {
        saucerCountSpawned += 1
        let kind: SaucerKind
        if let forcedKind {
            kind = forcedKind
        } else {
            // Matches `MetSrc`: first 6 spawns large, 7th+ small
            kind = saucerCountSpawned >= 7 ? .small : .large
        }
        let goRight = randBool()
        let speedX = 480.0 * Self.fixedToPx * Self.rockTickScale
        let vx = goRight ? speedX : -speedX
        let startX = goRight ? 4.0 : (Self.width - 4.0)
        let startY = Double(randByte() % 240)
        let (_, vy) = randomMeteorVelocity()
        saucer = SaucerState(
            kind: kind,
            x: startX,
            y: startY,
            vx: vx,
            vy: vy,
            courseTimer: 38,
            fireCooldown: 45
        )
        if !silent {
            soundEvents.append(kind == .small ? .smallSaucerHum : .largeSaucerHum)
        }
    }

    private func updateSaucerMovement(_ current: SaucerState, isDemo: Bool) {
        var s = current
        s.x += s.vx
        s.y = wrapY(s.y + s.vy)

        if (s.vx > 0 && s.x >= 300) || (s.vx < 0 && s.x <= 20) {
            saucer = nil
            if !isDemo { stopSaucerSound() }
            return
        }

        s.courseTimer -= 1
        if s.courseTimer <= 0 {
            s.courseTimer = 38
            let (_, newVY) = randomMeteorVelocity()
            s.vy = newVY
        }

        if !isDemo && ship.active && !shipJustKilled {
            s.fireCooldown -= 1
            let hasSaucerBullet = bullets.contains { $0.fromSaucer }
            if s.fireCooldown <= 0 && !hasSaucerBullet {
                s.fireCooldown = 36
                fireSaucerBullet(from: s)
            }
        }

        saucer = s
    }

    private func fireSaucerBullet(from s: SaucerState) {
        let speed: Double = 2.45
        var dx: Double
        var dy: Double
        if s.kind == .large {
            let theta = Double(randByte()) * (2.0 * Double.pi / 256.0)
            dx = cos(theta)
            dy = sin(theta)
        } else {
            // Aim at player with slight velocity lead + jitter (matching `itsalittlun`)
            dx = ship.x - s.x
            dy = ship.y - s.y
            let len = max(1.0, hypot(dx, dy))
            dx /= len
            dy /= len
            let jitterX = (Double(randByte()) - 128.0) / 128.0 * 0.22
            let jitterY = (Double(randByte()) - 128.0) / 128.0 * 0.22
            dx += jitterX
            dy += jitterY
            let norm = max(0.001, hypot(dx, dy))
            dx /= norm
            dy /= norm
        }
        bullets.append(BulletState(
            x: wrapX(s.x),
            y: wrapY(s.y),
            vx: dx * speed + (s.kind == .small ? ship.vx * 0.35 : 0),
            vy: dy * speed + (s.kind == .small ? ship.vy * 0.35 : 0),
            life: Self.saucerBulletLife,
            fromSaucer: true
        ))
        soundEvents.append(.saucerFire)
    }

    // MARK: - Collisions & Destruction

    private func checkCollisions() {
        var bulletsToRemove = Set<Int>()
        var meteorsToHit: [(index: Int, byPlayer: Bool)] = []
        var hitSaucerByPlayer = false

        // 1. Bullets vs meteors, saucers, and ship
        for (bi, b) in bullets.enumerated() {
            if bulletsToRemove.contains(bi) { continue }
            var hit = false

            if !b.fromSaucer, let s = saucer {
                if shapesOverlap(idA: 35, ax: b.x, ay: b.y, idB: s.kind.shapeID, bx: s.x, by: s.y) {
                    hitSaucerByPlayer = true
                    bulletsToRemove.insert(bi)
                    hit = true
                }
            }
            if hit { continue }

            if b.fromSaucer && ship.active && ship.hyperspaceTimer == 0 && !shipJustKilled {
                if shapesOverlap(idA: 35, ax: b.x, ay: b.y, idB: ship.shapeID, bx: ship.x, by: ship.y) {
                    bulletsToRemove.insert(bi)
                    killShip()
                    continue
                }
            }

            for (mi, m) in meteors.enumerated() {
                if meteorsToHit.contains(where: { $0.index == mi }) { continue }
                if shapesOverlap(idA: 35, ax: b.x, ay: b.y, idB: m.size.shapeID, bx: m.x, by: m.y) {
                    meteorsToHit.append((mi, !b.fromSaucer))
                    bulletsToRemove.insert(bi)
                    break
                }
            }
        }

        // 2. Player ship vs meteors & saucer
        if ship.active && ship.hyperspaceTimer == 0 && !shipJustKilled {
            if let s = saucer,
               shapesOverlap(idA: ship.shapeID, ax: ship.x, ay: ship.y, idB: s.kind.shapeID, bx: s.x, by: s.y) {
                killShip()
                destroySaucer(awardScore: true)
            } else {
                for (mi, m) in meteors.enumerated() {
                    if shapesOverlap(idA: ship.shapeID, ax: ship.x, ay: ship.y, idB: m.size.shapeID, bx: m.x, by: m.y) {
                        if !meteorsToHit.contains(where: { $0.index == mi }) {
                            meteorsToHit.append((mi, true))
                        }
                        killShip()
                        break
                    }
                }
            }
        }

        // Remove hit bullets (highest index first)
        for bi in bulletsToRemove.sorted(by: >) {
            bullets.remove(at: bi)
        }

        if hitSaucerByPlayer {
            destroySaucer(awardScore: true)
        }

        // Split/destroy hit meteors (highest index first)
        for entry in meteorsToHit.sorted(by: { $0.index > $1.index }) {
            guard entry.index < meteors.count else { continue }
            hitMeteor(at: entry.index, awardScore: entry.byPlayer)
        }
    }

    public func hitMeteor(at index: Int, awardScore: Bool) {
        guard index >= 0 && index < meteors.count else { return }
        let m = meteors.remove(at: index)
        spawnExplosion(x: m.x, y: m.y)
        soundEvents.append(.meteorExplode)
        hapticEvents.append(.hitMeteor)
        saucerWaitTicks = max(saucerWaitTicks, 18)

        if awardScore {
            addScore(m.size.scoreValue)
        }

        if let smaller = m.size.nextSmaller {
            let kickX = Double((randByte() & 31) * velocityParam) * Self.fixedToPx * Self.rockTickScale * 1.4
            let kickY = Double((randByte() & 31) * velocityParam) * Self.fixedToPx * Self.rockTickScale * 1.4
            meteors.append(MeteorState(
                id: nextMeteorID,
                size: smaller,
                x: m.x,
                y: m.y,
                vx: m.vx - kickX,
                vy: m.vy - kickY
            ))
            nextMeteorID += 1
            meteors.append(MeteorState(
                id: nextMeteorID,
                size: smaller,
                x: m.x,
                y: wrapY(m.y + 8),
                vx: m.vx + kickX,
                vy: m.vy + kickY
            ))
            nextMeteorID += 1
        }
    }

    private func destroySaucer(awardScore: Bool) {
        guard let s = saucer else { return }
        saucer = nil
        stopSaucerSound()
        spawnExplosion(x: s.x, y: s.y)
        soundEvents.append(.meteorExplode)
        hapticEvents.append(.hitSaucer)
        if awardScore {
            addScore(s.kind.scoreValue)
        }
    }

    public func killShip() {
        guard !shipJustKilled else { return }
        shipJustKilled = true
        let sx = ship.x
        let sy = ship.y
        ship.active = false
        ship.thrusting = false
        deathTimer = Self.shipDeathTicks
        stopSaucerSound()
        spawnExplosion(x: sx, y: sy)
        soundEvents.append(.shipExplode)
        hapticEvents.append(.shipExplode)
        debris.removeAll()
        for spec in Self.debrisSpecs {
            debris.append(DebrisState(
                shapeID: spec.shapeID,
                x: sx,
                y: sy,
                vx: spec.vx * Self.fixedToPx * Self.rockTickScale * 2.2,
                vy: spec.vy * Self.fixedToPx * Self.rockTickScale * 2.2,
                life: spec.life
            ))
        }
    }

    private func spawnExplosion(x: Double, y: Double) {
        if explosions.count >= Self.maxExplosions {
            explosions.removeFirst()
        }
        let dots = Self.expDirs.enumerated().map { idx, d in
            (dx: d.0, dy: d.1, startTick: Self.expLimTime[idx])
        }
        explosions.append(ExplosionBurst(x: x, y: y, ticksRemaining: 10, dots: dots))
    }

    // MARK: - Scoring & Audio Heartbeat

    public func addScore(_ points: Int) {
        score += points
        if score > highScore {
            highScore = score
        }
        while score >= nextExtraShipScore {
            lives += 1
            nextExtraShipScore += Self.extraShipThreshold
            extraShipBeepCount = 5
            extraShipBeepDelay = 1
            hapticEvents.append(.extraShip)
        }
    }

    private func stepAudioTimers() {
        beatCycleCount -= 1
        if beatCycleCount <= 0 {
            beatCycleCount = beatCycleTime
            if beatTimer > 5 { beatTimer -= 1 }
        }

        if extraShipBeepCount > 0 {
            extraShipBeepDelay -= 1
            if extraShipBeepDelay <= 0 {
                extraShipBeepDelay = 8
                extraShipBeepCount -= 1
                soundEvents.append(.extraShipBeep)
            }
            return
        }

        guard saucer == nil, ship.active, !shipJustKilled else { return }
        beatDelay -= 1
        if beatDelay <= 0 {
            beatDelay = beatTimer
            soundEvents.append(beatLowNext ? .heartbeatLow : .heartbeatHigh)
            beatLowNext.toggle()
        }
    }

    private func stopSaucerSound() {
        soundEvents.append(.stopSaucer)
    }

    // MARK: - Wrap & Exact Shape Collision

    private func wrapX(_ x: Double) -> Double {
        var v = x.truncatingRemainder(dividingBy: Self.width)
        if v < 0 { v += Self.width }
        return v
    }

    private func wrapY(_ y: Double) -> Double {
        var v = y.truncatingRemainder(dividingBy: Self.height)
        if v < 0 { v += Self.height }
        return v
    }

    private func wrappedDelta(_ d: Double, span: Double) -> Double {
        var v = d
        if v > span * 0.5 { v -= span }
        if v < -span * 0.5 { v += span }
        return v
    }

    public func shapesOverlap(idA: Int, ax: Double, ay: Double, idB: Int, bx: Double, by: Double) -> Bool {
        let sa = MeteorsShapesData.shape(idA)
        let sb = MeteorsShapesData.shape(idB)

        // Wrap-aware centre-to-centre offset
        let dx = wrappedDelta(bx - ax, span: Self.width)
        let dy = wrappedDelta(by - ay, span: Self.height)

        // Fast AABB reject in centred coordinates
        let halfWA = Double(sa.width) * 0.5
        let halfHA = Double(sa.height) * 0.5
        let halfWB = Double(sb.width) * 0.5
        let halfHB = Double(sb.height) * 0.5
        if abs(dx) > halfWA + halfWB + 1.0 || abs(dy) > halfHA + halfHB + 1.0 {
            return false
        }

        // Exact pixel overlap (within 1 px tolerance matching BBC XOR raster collision)
        let acx = sa.centerX, acy = sa.centerY
        let bcx = sb.centerX, bcy = sb.centerY
        for pa in sa.points {
            let pax = Double(pa.x) - acx
            let pay = Double(pa.y) - acy
            for pb in sb.points {
                let pbx = dx + (Double(pb.x) - bcx)
                let pby = dy + (Double(pb.y) - bcy)
                if abs(pax - pbx) <= 1.0 && abs(pay - pby) <= 1.0 {
                    return true
                }
            }
        }
        return false
    }
}
