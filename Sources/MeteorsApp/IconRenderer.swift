import BBCIconMask
import CoreGraphics
import Foundation

enum IconRenderer {
    static func render(to outURL: URL) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let bg = CGColor(red: 0.02, green: 0.04, blue: 0.11, alpha: 1.0)
        BBCIconMask.render(to: outURL, backgroundColor: bg) { ctx, rect in
            let w = rect.width
            let h = rect.height

            // Deep cobalt-violet nebula sky
            let nebulaCols = [
                CGColor(red: 0.14, green: 0.24, blue: 0.48, alpha: 1.0),
                CGColor(red: 0.06, green: 0.10, blue: 0.28, alpha: 1.0),
                CGColor(red: 0.02, green: 0.03, blue: 0.09, alpha: 1.0),
            ] as CFArray
            if let g = CGGradient(colorsSpace: cs, colors: nebulaCols, locations: [0.0, 0.52, 1.0]) {
                ctx.drawRadialGradient(
                    g,
                    startCenter: CGPoint(x: rect.minX + w * 0.24, y: rect.minY + h * 0.78),
                    startRadius: 20,
                    endCenter: CGPoint(x: rect.midX, y: rect.midY),
                    endRadius: w * 0.92,
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }

            // Warm diagonal magenta/amber cosmic haze accent
            let hazeCols = [
                CGColor(red: 0.56, green: 0.12, blue: 0.44, alpha: 0.42),
                CGColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0),
            ] as CFArray
            if let g = CGGradient(colorsSpace: cs, colors: hazeCols, locations: [0.0, 1.0]) {
                ctx.drawRadialGradient(
                    g,
                    startCenter: CGPoint(x: rect.minX + w * 0.76, y: rect.minY + h * 0.72),
                    startRadius: 10,
                    endCenter: CGPoint(x: rect.minX + w * 0.76, y: rect.minY + h * 0.72),
                    endRadius: w * 0.55,
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }

            // Subtle ringed planet upper-right
            let pc = CGPoint(x: rect.minX + w * 0.78, y: rect.minY + h * 0.30)
            let pr = w * 0.16
            ctx.saveGState()
            ctx.translateBy(x: pc.x, y: pc.y)
            ctx.rotate(by: -0.32)
            ctx.setStrokeColor(CGColor(red: 0.45, green: 0.68, blue: 0.92, alpha: 0.42))
            ctx.setLineWidth(14)
            ctx.strokeEllipse(in: CGRect(x: -pr * 1.9, y: -pr * 0.42, width: pr * 3.8, height: pr * 0.84))
            ctx.restoreGState()

            ctx.saveGState()
            let pRect = CGRect(x: pc.x - pr, y: pc.y - pr, width: pr * 2, height: pr * 2)
            ctx.addEllipse(in: pRect)
            ctx.clip()
            if let pg = CGGradient(colorsSpace: cs, colors: [
                CGColor(red: 0.32, green: 0.56, blue: 0.84, alpha: 1),
                CGColor(red: 0.08, green: 0.18, blue: 0.38, alpha: 1),
                CGColor(red: 0.02, green: 0.04, blue: 0.10, alpha: 1),
            ] as CFArray, locations: [0, 0.55, 1]) {
                ctx.drawRadialGradient(
                    pg,
                    startCenter: CGPoint(x: pc.x - pr * 0.45, y: pc.y + pr * 0.4),
                    startRadius: 4,
                    endCenter: pc,
                    endRadius: pr * 1.15,
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }
            ctx.restoreGState()

            // Twinkling starfield
            var seed: UInt64 = 0x2027_4145
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
            }
            for _ in 0..<95 {
                let sx = rect.minX + rnd() * w
                let sy = rect.minY + rnd() * h
                let sr = 1.4 + rnd() * 3.0
                ctx.setFillColor(CGColor(red: 0.85, green: 0.94, blue: 1.0, alpha: 0.30 + rnd() * 0.65))
                ctx.fillEllipse(in: CGRect(x: sx - sr, y: sy - sr, width: sr * 2, height: sr * 2))
            }

            // Large sunlit cratered asteroid with glowing cyan fissures (upper-left)
            HiResArtwork.drawAsteroid(in: ctx, rect: CGRect(x: rect.minX + w * 0.02, y: rect.minY + h * 0.44, width: w * 0.48, height: h * 0.48), variant: 0)
            // Secondary medium asteroid (lower-left)
            HiResArtwork.drawAsteroid(in: ctx, rect: CGRect(x: rect.minX + w * 0.12, y: rect.minY + h * 0.08, width: w * 0.25, height: w * 0.25), variant: 2)
            // Magenta interceptor saucer (upper-right)
            HiResArtwork.drawSaucer(in: ctx, rect: CGRect(x: rect.minX + w * 0.56, y: rect.minY + h * 0.68, width: w * 0.34, height: h * 0.21), small: true)

            // Twin plasma bolts streaking from starfighter toward asteroid
            HiResArtwork.drawBolt(
                in: ctx,
                rect: CGRect(x: rect.minX + w * 0.44, y: rect.minY + h * 0.47, width: w * 0.09, height: w * 0.09),
                core: CGColor(red: 1, green: 1, blue: 0.92, alpha: 1),
                halo: CGColor(red: 1, green: 0.48, blue: 0.08, alpha: 0.92)
            )
            HiResArtwork.drawBolt(
                in: ctx,
                rect: CGRect(x: rect.minX + w * 0.37, y: rect.minY + h * 0.54, width: w * 0.12, height: w * 0.12),
                core: CGColor(red: 1, green: 1, blue: 0.92, alpha: 1),
                halo: CGColor(red: 1, green: 0.40, blue: 0.05, alpha: 0.92)
            )

            // Hero banking titanium starfighter with glowing cyan ion cones
            ctx.saveGState()
            let shipCenter = CGPoint(x: rect.minX + w * 0.60, y: rect.minY + h * 0.36)
            ctx.translateBy(x: shipCenter.x, y: shipCenter.y)
            ctx.rotate(by: 0.72) // banking up-left into combat
            HiResArtwork.drawShip(in: ctx, rect: CGRect(x: -w * 0.27, y: -w * 0.27, width: w * 0.54, height: w * 0.54), thrusting: true)
            ctx.restoreGState()
        }
    }
}
