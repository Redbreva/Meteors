import BBCController
import Foundation
import MeteorsCore
import XCTest

final class MeteorsCoreTests: XCTestCase {
    private func makeGame(seed: UInt32 = 0x1982_1234) -> MeteorsGame {
        let hs = MeteorsHighScoreStore(fileURL: nil)
        return MeteorsGame(highScores: hs, seed: seed)
    }

    func testAll43ShapesDecodedWithExpectedDimensions() {
        XCTAssertEqual(MeteorsShapesData.all.count, 43)
        // Ship pointing up (0) & left (8)
        XCTAssertEqual(MeteorsShapesData.shape(0).width, 9)
        XCTAssertEqual(MeteorsShapesData.shape(0).height, 13)
        XCTAssertEqual(MeteorsShapesData.shape(8).width, 13)
        XCTAssertEqual(MeteorsShapesData.shape(8).height, 9)
        // Meteors (32, 33, 34)
        XCTAssertEqual(MeteorsShapesData.shape(32).width, 30)
        XCTAssertEqual(MeteorsShapesData.shape(32).height, 27)
        XCTAssertEqual(MeteorsShapesData.shape(33).width, 17)
        XCTAssertEqual(MeteorsShapesData.shape(33).height, 16)
        XCTAssertEqual(MeteorsShapesData.shape(34).width, 9)
        XCTAssertEqual(MeteorsShapesData.shape(34).height, 8)
        // Bullet (35), Small saucer (36), Large saucer (42)
        XCTAssertEqual(MeteorsShapesData.shape(35).width, 3)
        XCTAssertEqual(MeteorsShapesData.shape(36).width, 11)
        XCTAssertEqual(MeteorsShapesData.shape(42).width, 23)
        XCTAssertEqual(MeteorsShapesData.spareShipGlyph.count, 8)
    }

    func testShipRotationThrustAndDrag() {
        let g = makeGame()
        g.startNewGame()
        let initialShape = g.ship.shipShape
        g.stepTick(input: InputState(rotateLeft: true))
        XCTAssertEqual(g.ship.shipShape, (initialShape + 1) & 63)
        g.stepTick(input: InputState(rotateRight: true))
        XCTAssertEqual(g.ship.shipShape, initialShape)

        // Thrust straight up (angle 0 -> +Y velocity)
        g.ship.vx = 0
        g.ship.vy = 0
        g.ship.shipShape = 0
        for _ in 0..<10 {
            g.stepTick(input: InputState(thrust: true))
        }
        XCTAssertGreaterThan(g.ship.vy, 0.2)
        let speedAfterThrust = g.ship.vy

        // Drag reduces velocity over 16 ticks without thrust
        for _ in 0..<16 {
            g.stepTick(input: InputState())
        }
        XCTAssertLessThan(g.ship.vy, speedAfterThrust)
        XCTAssertGreaterThan(g.ship.vy, 0)
    }

    func testPlayerBulletLimitAndLifetime() {
        let g = makeGame()
        g.startNewGame()
        g.meteors.removeAll()
        for _ in 0..<6 {
            g.firePlayerBullet()
        }
        XCTAssertEqual(g.bullets.count, MeteorsGame.maxPlayerBullets)
        for b in g.bullets {
            XCTAssertEqual(b.life, MeteorsGame.playerBulletLife)
            XCTAssertFalse(b.fromSaucer)
        }
        for _ in 0..<MeteorsGame.playerBulletLife {
            g.stepTick(input: InputState())
        }
        XCTAssertTrue(g.bullets.isEmpty)
    }

    func testMeteorSplittingAndScoring() {
        let g = makeGame()
        g.startNewGame()
        g.meteors = [MeteorState(id: 99, size: .large, x: 50, y: 50, vx: 0, vy: 0)]

        g.hitMeteor(at: 0, awardScore: true)
        XCTAssertEqual(g.score, 20)
        XCTAssertEqual(g.meteors.count, 2)
        XCTAssertTrue(g.meteors.allSatisfy { $0.size == .medium })

        g.hitMeteor(at: 0, awardScore: true)
        XCTAssertEqual(g.score, 70)
        XCTAssertEqual(g.meteors.count, 3)
        XCTAssertEqual(g.meteors.filter { $0.size == .small }.count, 2)

        if let smallIdx = g.meteors.firstIndex(where: { $0.size == .small }) {
            g.hitMeteor(at: smallIdx, awardScore: true)
        }
        XCTAssertEqual(g.score, 170)
        XCTAssertEqual(g.meteors.count, 2)
    }

    func testExtraShipAtTenThousandPoints() {
        let g = makeGame()
        g.startNewGame()
        let startLives = g.lives // 2 spare after spawning active ship
        g.addScore(9_950)
        XCTAssertEqual(g.lives, startLives)
        g.addScore(50)
        XCTAssertEqual(g.lives, startLives + 1)
        g.addScore(10_000)
        XCTAssertEqual(g.lives, startLives + 2)
    }

    func testWaveProgressionVelocityCapAndCounts() {
        let g = makeGame()
        g.startNewGame()
        XCTAssertEqual(g.sheet, 1)
        XCTAssertEqual(g.meteors.count, 4)
        XCTAssertEqual(g.velocityParam, 4)

        g.meteors.removeAll()
        g.spawnNextSheet()
        XCTAssertEqual(g.sheet, 2)
        XCTAssertEqual(g.meteors.count, 5)
        XCTAssertEqual(g.velocityParam, 5)

        g.meteors.removeAll()
        g.spawnNextSheet()
        XCTAssertEqual(g.sheet, 3)
        XCTAssertEqual(g.meteors.count, 5)

        g.meteors.removeAll()
        g.spawnNextSheet()
        XCTAssertEqual(g.sheet, 4)
        XCTAssertEqual(g.meteors.count, 6)

        for _ in 0..<10 {
            g.meteors.removeAll()
            g.spawnNextSheet()
        }
        XCTAssertEqual(g.velocityParam, MeteorsGame.maxVelocityParam)
    }

    func testHyperspaceDelaySafeAndFatal() {
        let g = makeGame()
        g.startNewGame()
        g.meteors.removeAll()
        g.ship.vx = 2.0
        g.ship.vy = -1.5
        g.nextHyperspaceRandomRoll = 200 // >= 40 -> survives
        g.stepTick(input: InputState(hyperspace: true))
        XCTAssertEqual(g.ship.hyperspaceTimer, MeteorsGame.hyperspaceDelay)
        for _ in 0..<MeteorsGame.hyperspaceDelay {
            g.stepTick(input: InputState())
        }
        XCTAssertTrue(g.ship.active)
        XCTAssertEqual(g.ship.vx, 0)
        XCTAssertEqual(g.ship.vy, 0)

        // Fatal hyperspace roll (< 40)
        g.nextHyperspaceRandomRoll = 10
        g.stepTick(input: InputState(hyperspace: true))
        for _ in 0..<MeteorsGame.hyperspaceDelay {
            g.stepTick(input: InputState())
        }
        XCTAssertFalse(g.ship.active)
        XCTAssertEqual(g.debris.count, 5)
    }

    func testSaucerLargeThenSmallTransition() {
        let g = makeGame()
        g.startNewGame()
        for i in 1...6 {
            g.spawnSaucer(silent: true)
            XCTAssertEqual(g.saucer?.kind, .large, "Spawn \(i) should be large")
            XCTAssertFalse(g.activeBulletPaletteIsMagenta)
        }
        g.spawnSaucer(silent: true)
        XCTAssertEqual(g.saucer?.kind, .small, "Spawn 7 should be small")
        XCTAssertTrue(g.activeBulletPaletteIsMagenta)
    }

    func testWaitspaceClearZone() {
        let g = makeGame()
        g.startNewGame()
        g.meteors = [MeteorState(id: 1, size: .large, x: 140, y: 110, vx: 0, vy: 0)]
        XCTAssertFalse(g.isSafeToSpawnShip())

        g.meteors = [MeteorState(id: 1, size: .large, x: 20, y: 20, vx: 0, vy: 0)]
        XCTAssertTrue(g.isSafeToSpawnShip())

        g.spawnSaucer(kind: .large, silent: true)
        XCTAssertFalse(g.isSafeToSpawnShip())
    }

    func testShapeCollisionAccuracy() {
        let g = makeGame()
        // Ship overlapping large meteor's outline (left edge ~14px left of centre)
        XCTAssertTrue(g.shapesOverlap(idA: 0, ax: 147, ay: 128, idB: 32, bx: 160, by: 128))
        // Far apart does not overlap
        XCTAssertFalse(g.shapesOverlap(idA: 0, ax: 160, ay: 128, idB: 32, bx: 260, by: 128))
        // Toroidal wrap edge overlap (ship at x=2 overlaps meteor centred at x=306 -> left edge at 306-14=292, right edge at 306+15=321->1)
        XCTAssertTrue(g.shapesOverlap(idA: 0, ax: 2, ay: 120, idB: 32, bx: 306, by: 120))
    }

    func testHighScoreSeedAndPersistence() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("meteors-hs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let url = dir.appendingPathComponent("highscores.json")
        let store = MeteorsHighScoreStore(fileURL: url)
        XCTAssertEqual(store.entries.count, 10)
        XCTAssertEqual(store.entries.first?.name, "Acornsoft")
        XCTAssertEqual(store.entries.first?.score, 1000)

        let rank = store.insert(name: "Mark", score: 2500, sheet: 3)
        XCTAssertEqual(rank, 0)

        let reloaded = MeteorsHighScoreStore(fileURL: url)
        XCTAssertEqual(reloaded.entries.first?.name, "Mark")
        XCTAssertEqual(reloaded.entries.first?.score, 2500)
        XCTAssertEqual(reloaded.entries.first?.sheet, 3)
    }

    func testControllerSessionDisconnectReconnectAndLowBattery() {
        var connected = true
        var battery: BBCControllerBattery? = BBCControllerBattery(percent: 15, isCharging: false)
        let monitor = BBCControllerMonitor(
            controllerPresenceProvider: { connected },
            batteryProvider: { battery }
        )
        let defaults = UserDefaults(suiteName: "meteors-test-\(UUID().uuidString)")!
        let session = BBCControllerSession(
            monitor: monitor,
            allowedModes: [.keys, .joystick],
            defaults: defaults,
            defaultsKey: "controlMode"
        )
        session.selectMode(.joystick)
        XCTAssertTrue(session.isJoystickActive)
        XCTAssertTrue(session.showLowBatteryBanner)

        // Plugging in clears low-battery toast
        battery = BBCControllerBattery(percent: 15, isCharging: true)
        _ = session.tick(dt: 0.016, isPlaying: true, isPaused: false, allowBatteryPopup: true)
        XCTAssertFalse(session.showLowBatteryBanner)

        // Disconnect auto-pauses and preserves joystick preference
        connected = false
        let disc = session.tick(dt: 0.016, isPlaying: true, isPaused: false, allowBatteryPopup: false)
        XCTAssertTrue(disc.shouldAutoPause)
        XCTAssertEqual(session.mode, .keys)
        XCTAssertTrue(session.preferredJoystick)
        XCTAssertEqual(session.pauseBanner, .disconnected)

        // Reconnect restores joystick automatically
        connected = true
        let rec = session.tick(dt: 0.016, isPlaying: false, isPaused: true, allowBatteryPopup: false)
        XCTAssertTrue(rec.didReconnect)
        XCTAssertEqual(session.mode, .joystick)
        XCTAssertEqual(session.pauseBanner, .reconnected)
    }
}
