import Foundation
import MeteorsCore
import simd

/// Visual-only HDR particle, shockwave, camera shake, and flash engine for 2027 Hi-Res mode.
final class VFXEngine {
    struct Particle {
        var x: Float
        var y: Float
        var vx: Float
        var vy: Float
        var size: Float
        var life: Float
        var maxLife: Float
        var col: RGBA
        var sprite: String
    }

    struct Ring {
        var x: Float
        var y: Float
        var startRadius: Float
        var endRadius: Float
        var life: Float
        var maxLife: Float
        var col: RGBA
    }

    var particles: [Particle] = []
    var rings: [Ring] = []
    var shakeTime: Float = 0
    var shakeStrength: Float = 0
    var flashRGB = SIMD3<Float>(1, 0.9, 0.7)
    var flashAlpha: Float = 0

    private var seed: UInt64 = 0x51A4_2027
    private var trailAccum: Float = 0

    private func rnd() -> Float {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Float((seed >> 33) & 0xFFFF) / Float(0xFFFF)
    }

    func reset() {
        particles.removeAll(keepingCapacity: true)
        rings.removeAll(keepingCapacity: true)
        shakeTime = 0
        shakeStrength = 0
        flashAlpha = 0
    }

    func spawnThruster(x: Float, y: Float, angleRad: Float) {
        let dirX = sinf(angleRad)
        let dirY = -cosf(angleRad)
        for _ in 0..<2 {
            let spread = (rnd() - 0.5) * 0.55
            let spd = 85 + rnd() * 140
            let ca = cosf(spread), sa = sinf(spread)
            let vx = (dirX * ca - dirY * sa) * spd
            let vy = (dirX * sa + dirY * ca) * spd
            let isHot = rnd() > 0.45
            particles.append(Particle(
                x: x + dirX * 14 + (rnd() - 0.5) * 4,
                y: y + dirY * 14 + (rnd() - 0.5) * 4,
                vx: vx, vy: vy,
                size: isHot ? 14 : 22,
                life: 0.14 + rnd() * 0.14,
                maxLife: 0.28,
                col: isHot ? color(0.65, 0.98, 1.0, 1.0, intensity: 2.0) : color(0.08, 0.55, 1.0, 0.85, intensity: 1.5),
                sprite: "dot"
            ))
        }
    }

    func spawnExplosion(x: Float, y: Float, style: ExplosionStyle) {
        switch style {
        case .meteor(let count):
            rings.append(Ring(x: x, y: y, startRadius: 10, endRadius: 96, life: 0.40, maxLife: 0.40,
                              col: color(0.25, 0.92, 1.0, 1.0, intensity: 1.9)))
            particles.append(Particle(x: x, y: y, vx: 0, vy: 0, size: 78, life: 0.18, maxLife: 0.18,
                                      col: color(1.0, 0.88, 0.62, 1.0, intensity: 2.8), sprite: "spark"))
            for _ in 0..<count {
                let a = rnd() * 2.0 * .pi
                let spd = 55 + rnd() * 230
                let cyan = rnd() > 0.52
                particles.append(Particle(
                    x: x, y: y,
                    vx: cosf(a) * spd, vy: sinf(a) * spd,
                    size: cyan ? 8 + rnd() * 10 : 12 + rnd() * 14,
                    life: 0.30 + rnd() * 0.42,
                    maxLife: 0.72,
                    col: cyan ? color(0.18, 0.96, 1.0, 1.0, intensity: 2.2) : color(1.0, 0.55, 0.14, 1.0, intensity: 2.4),
                    sprite: rnd() > 0.7 ? "spark" : "dot"
                ))
            }
            addShake(0.18, strength: 0.0045)

        case .saucer(let small):
            let primary = small ? color(1.0, 0.20, 0.92, 1.0, intensity: 2.6) : color(1.0, 0.24, 0.14, 1.0, intensity: 2.6)
            rings.append(Ring(x: x, y: y, startRadius: 14, endRadius: 140, life: 0.52, maxLife: 0.52, col: primary))
            particles.append(Particle(x: x, y: y, vx: 0, vy: 0, size: 110, life: 0.24, maxLife: 0.24,
                                      col: color(1.0, 0.95, 1.0, 1.0, intensity: 3.0), sprite: "spark"))
            for _ in 0..<28 {
                let a = rnd() * 2.0 * .pi
                let spd = 70 + rnd() * 280
                particles.append(Particle(
                    x: x, y: y, vx: cosf(a) * spd, vy: sinf(a) * spd,
                    size: 10 + rnd() * 16, life: 0.38 + rnd() * 0.48, maxLife: 0.86,
                    col: rnd() > 0.35 ? primary : color(1.0, 0.92, 0.45, 1.0, intensity: 2.4),
                    sprite: "dot"
                ))
            }
            addShake(0.30, strength: 0.008)
            flashRGB = small ? SIMD3<Float>(1.0, 0.2, 0.85) : SIMD3<Float>(1.0, 0.28, 0.15)
            flashAlpha = 0.22

        case .ship:
            rings.append(Ring(x: x, y: y, startRadius: 16, endRadius: 220, life: 0.68, maxLife: 0.68,
                              col: color(1.0, 0.72, 0.22, 1.0, intensity: 2.5)))
            rings.append(Ring(x: x, y: y, startRadius: 10, endRadius: 150, life: 0.48, maxLife: 0.48,
                              col: color(0.28, 0.96, 1.0, 1.0, intensity: 2.4)))
            particles.append(Particle(x: x, y: y, vx: 0, vy: 0, size: 180, life: 0.32, maxLife: 0.32,
                                      col: color(1.0, 0.96, 0.80, 1.0, intensity: 3.4), sprite: "spark"))
            for _ in 0..<48 {
                let a = rnd() * 2.0 * .pi
                let spd = 45 + rnd() * 340
                let tier = rnd()
                let pCol: RGBA
                if tier < 0.45 {
                    pCol = color(1.0, 0.56, 0.10, 1.0, intensity: 2.6)
                } else if tier < 0.8 {
                    pCol = color(1.0, 0.92, 0.42, 1.0, intensity: 2.8)
                } else {
                    pCol = color(0.22, 0.92, 1.0, 1.0, intensity: 2.2)
                }
                particles.append(Particle(
                    x: x, y: y, vx: cosf(a) * spd, vy: sinf(a) * spd,
                    size: 10 + rnd() * 22, life: 0.50 + rnd() * 0.70, maxLife: 1.2,
                    col: pCol, sprite: rnd() > 0.65 ? "spark" : "dot"
                ))
            }
            addShake(0.55, strength: 0.015)
            flashRGB = SIMD3<Float>(1.0, 0.84, 0.48)
            flashAlpha = 0.42

        case .hyperspace:
            rings.append(Ring(x: x, y: y, startRadius: 84, endRadius: 8, life: 0.32, maxLife: 0.32,
                              col: color(0.22, 0.95, 1.0, 1.0, intensity: 2.8)))
            rings.append(Ring(x: x, y: y, startRadius: 12, endRadius: 112, life: 0.40, maxLife: 0.40,
                              col: color(0.75, 0.32, 1.0, 1.0, intensity: 2.3)))
            flashRGB = SIMD3<Float>(0.25, 0.85, 1.0)
            flashAlpha = 0.18
        }
    }

    func spawnBoltTrail(x: Float, y: Float, fromSaucer: Bool) {
        particles.append(Particle(
            x: x, y: y, vx: (rnd() - 0.5) * 14, vy: (rnd() - 0.5) * 14,
            size: fromSaucer ? 11 : 12,
            life: 0.12, maxLife: 0.12,
            col: fromSaucer ? color(1.0, 0.18, 0.78, 0.75, intensity: 1.8) : color(1.0, 0.68, 0.18, 0.8, intensity: 1.8),
            sprite: "dot"
        ))
    }

    func addShake(_ duration: Float, strength: Float) {
        shakeTime = max(shakeTime, duration)
        shakeStrength = max(shakeStrength, strength)
    }

    enum ExplosionStyle {
        case meteor(Int)
        case saucer(small: Bool)
        case ship
        case hyperspace
    }

    func update(dt: Float, game: MeteorsGame, toScreen: (Double, Double) -> (Float, Float)) {
        if shakeTime > 0 {
            shakeTime = max(0, shakeTime - dt)
            if shakeTime == 0 { shakeStrength = 0 }
        }
        if flashAlpha > 0 {
            flashAlpha = max(0, flashAlpha - dt * 1.4)
        }

        // Update particles
        var keptP: [Particle] = []
        keptP.reserveCapacity(particles.count)
        for var p in particles {
            p.life -= dt
            if p.life <= 0 { continue }
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.vx *= (1.0 - min(0.9, dt * 1.6))
            p.vy *= (1.0 - min(0.9, dt * 1.6))
            keptP.append(p)
        }
        particles = keptP

        // Update shockwave rings
        var keptR: [Ring] = []
        keptR.reserveCapacity(rings.count)
        for var r in rings {
            r.life -= dt
            if r.life <= 0 { continue }
            keptR.append(r)
        }
        rings = keptR

        // Periodic bolt & thruster trails
        trailAccum += dt
        if trailAccum >= 0.024 {
            trailAccum = 0
            if game.mode == .playing && game.ship.active && game.ship.hyperspaceTimer == 0 && game.ship.thrusting {
                let (sx, sy) = toScreen(game.ship.x, game.ship.y)
                spawnThruster(x: sx, y: sy, angleRad: Float(game.ship.shipShape) * (.pi / 32.0))
            }
            for b in game.bullets {
                let (bx, by) = toScreen(b.x, b.y)
                spawnBoltTrail(x: bx, y: by, fromSaucer: b.fromSaucer)
            }
        }
    }

    func draw(into additive: inout SpriteBatch) {
        for r in rings {
            let t = 1.0 - (r.life / max(0.01, r.maxLife))
            let rad = r.startRadius + (r.endRadius - r.startRadius) * t
            let a = powf(1.0 - t, 1.4)
            additive.sprite("ring", x: r.x, y: r.y, w: rad * 2, h: rad * 2, color: glow(r.col, a))
        }
        for p in particles {
            let t = max(0, p.life / max(0.01, p.maxLife))
            let s = p.size * (0.45 + 0.55 * t)
            additive.sprite(p.sprite, x: p.x, y: p.y, w: s, h: s, color: glow(p.col, t))
        }
    }

    func shakeOffset(time: Float) -> SIMD2<Float> {
        guard shakeTime > 0, shakeStrength > 0 else { return .zero }
        let k = shakeStrength * min(1.0, shakeTime * 4.0)
        return SIMD2(sinf(time * 91.3) * k, cosf(time * 113.7) * k)
    }
}
