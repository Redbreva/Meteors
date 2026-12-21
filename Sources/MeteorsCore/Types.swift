import Foundation

public enum GameMode: Equatable, Sendable {
    case title
    case playing
    case paused
    case gameOver
    case highScoreEntry
}

public enum SubPage: Equatable, Sendable {
    case none
    case highScores
    case controls
    case briefing
}

public enum MeteorSize: Int, Equatable, Sendable {
    case large = 0   // shape 32, 20 pts
    case medium = 1  // shape 33, 50 pts
    case small = 2   // shape 34, 100 pts

    public var shapeID: Int { 32 + rawValue }

    public var scoreValue: Int {
        switch self {
        case .large: return 20
        case .medium: return 50
        case .small: return 100
        }
    }

    public var nextSmaller: MeteorSize? {
        switch self {
        case .large: return .medium
        case .medium: return .small
        case .small: return nil
        }
    }
}

public enum SaucerKind: Int, Equatable, Sendable {
    case large = 0   // shape 42, red, 200 pts
    case small = 1   // shape 36, magenta, 1000 pts

    public var shapeID: Int {
        switch self {
        case .large: return 42
        case .small: return 36
        }
    }

    public var scoreValue: Int {
        switch self {
        case .large: return 200
        case .small: return 1000
        }
    }
}

public struct InputState: Equatable, Sendable {
    public var rotateLeft: Bool = false
    public var rotateRight: Bool = false
    public var thrust: Bool = false
    public var fire: Bool = false
    public var hyperspace: Bool = false

    public init(
        rotateLeft: Bool = false,
        rotateRight: Bool = false,
        thrust: Bool = false,
        fire: Bool = false,
        hyperspace: Bool = false
    ) {
        self.rotateLeft = rotateLeft
        self.rotateRight = rotateRight
        self.thrust = thrust
        self.fire = fire
        self.hyperspace = hyperspace
    }
}

public struct ShipState: Equatable, Sendable {
    public var active: Bool = false
    public var x: Double = 160
    public var y: Double = 128
    public var vx: Double = 0
    public var vy: Double = 0
    /// `0..<64`; shifted right by 1 gives shape index `0..<32`.
    public var shipShape: Int = 0
    public var shapeID: Int { (shipShape >> 1) & 31 }
    public var hyperspaceTimer: Int = 0
    public var thrusting: Bool = false

    public init(
        active: Bool = false,
        x: Double = 160,
        y: Double = 128,
        vx: Double = 0,
        vy: Double = 0,
        shipShape: Int = 0,
        hyperspaceTimer: Int = 0,
        thrusting: Bool = false
    ) {
        self.active = active
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.shipShape = shipShape
        self.hyperspaceTimer = hyperspaceTimer
        self.thrusting = thrusting
    }
}

public struct MeteorState: Equatable, Sendable {
    public var id: Int
    public var size: MeteorSize
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double

    public init(id: Int, size: MeteorSize, x: Double, y: Double, vx: Double, vy: Double) {
        self.id = id
        self.size = size
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
    }
}

public struct BulletState: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var life: Int
    public var fromSaucer: Bool

    public init(x: Double, y: Double, vx: Double, vy: Double, life: Int, fromSaucer: Bool) {
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.life = life
        self.fromSaucer = fromSaucer
    }
}

public struct SaucerState: Equatable, Sendable {
    public var kind: SaucerKind
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var courseTimer: Int
    public var fireCooldown: Int

    public init(kind: SaucerKind, x: Double, y: Double, vx: Double, vy: Double, courseTimer: Int, fireCooldown: Int) {
        self.kind = kind
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.courseTimer = courseTimer
        self.fireCooldown = fireCooldown
    }
}

public struct DebrisState: Equatable, Sendable {
    public var shapeID: Int // 37..41
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var life: Int

    public init(shapeID: Int, x: Double, y: Double, vx: Double, vy: Double, life: Int) {
        self.shapeID = shapeID
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.life = life
    }
}

public struct ExplosionBurst: Equatable, Sendable {
    public var x: Double
    public var y: Double
    /// Counts down from `10` to `0` (`Meteors` `extime`).
    public var ticksRemaining: Int
    /// 8 expanding dot positions relative to centre.
    public var dots: [(dx: Double, dy: Double, startTick: Int)]

    public static func == (lhs: ExplosionBurst, rhs: ExplosionBurst) -> Bool {
        lhs.x == rhs.x && lhs.y == rhs.y && lhs.ticksRemaining == rhs.ticksRemaining
    }
}

public enum SoundEvent: Equatable, Sendable {
    case fire
    case extraShipBeep
    case meteorExplode
    case shipExplode
    case saucerFire
    case largeSaucerHum
    case smallSaucerHum
    case stopSaucer
    case heartbeatLow
    case heartbeatHigh
    case hyperspace
}

public enum HapticEvent: Equatable, Sendable {
    case fire
    case hitMeteor
    case hitSaucer
    case shipExplode
    case extraShip
    case hyperspace
}
