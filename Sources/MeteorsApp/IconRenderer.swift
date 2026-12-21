import BBCIconMask
import CoreGraphics
import Foundation
import MeteorsCore

enum IconRenderer {
    static func render(to outURL: URL) {
        let bg = CGColor(red: 0.02, green: 0.03, blue: 0.09, alpha: 1.0)
        BBCIconMask.render(to: outURL, backgroundColor: bg) { ctx, rect in
            let w = rect.width
            let h = rect.height

            // Deep space radial indigo glow
            let cs = CGColorSpaceCreateDeviceRGB()
            let gradColors = [
                CGColor(red: 0.08, green: 0.16, blue: 0.34, alpha: 1.0),
                CGColor(red: 0.02, green: 0.04, blue: 0.13, alpha: 1.0),
                CGColor(red: 0.0, green: 0.01, blue: 0.03, alpha: 1.0),
            ] as CFArray
            if let grad = CGGradient(colorsSpace: cs, colors: gradColors, locations: [0.0, 0.55, 1.0]) {
                ctx.drawRadialGradient(
                    grad,
                    startCenter: CGPoint(x: rect.midX - w * 0.12, y: rect.midY + h * 0.14),
                    startRadius: 20,
                    endCenter: CGPoint(x: rect.midX, y: rect.midY),
                    endRadius: w * 0.75,
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }

            // Crisp retro starfield
            var seed: UInt64 = 0x1982_4145
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
            }
            for _ in 0..<70 {
                let sx = rect.minX + rnd() * w
                let sy = rect.minY + rnd() * h
                let sr = 1.6 + rnd() * 3.2
                let alpha = 0.35 + rnd() * 0.65
                ctx.setFillColor(CGColor(red: 0.85, green: 0.95, blue: 1.0, alpha: alpha))
                ctx.fillEllipse(in: CGRect(x: sx - sr, y: sy - sr, width: sr * 2, height: sr * 2))
            }

            // Helper to draw an authentic BBC shape scaled crisply with subtle glow
            func drawShape(_ id: Int, cx: CGFloat, cy: CGFloat, pixel: CGFloat, fill: CGColor, glow: CGColor) {
                let shape = MeteorsShapesData.shape(id)
                let scx = CGFloat(shape.centerX)
                let scy = CGFloat(shape.centerY)
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: pixel * 2.2, color: glow)
                ctx.setFillColor(fill)
                for p in shape.points {
                    let x = cx + (CGFloat(p.x) - scx) * pixel - pixel * 0.5
                    let y = cy + (CGFloat(p.y) - scy) * pixel - pixel * 0.5
                    ctx.fill(CGRect(x: x, y: y, width: pixel + 0.5, height: pixel + 0.5))
                }
                ctx.restoreGState()
            }

            let cyan = CGColor(red: 0.0, green: 0.96, blue: 1.0, alpha: 1.0)
            let cyanGlow = CGColor(red: 0.0, green: 0.72, blue: 1.0, alpha: 0.75)
            let yellow = CGColor(red: 1.0, green: 0.96, blue: 0.12, alpha: 1.0)
            let yellowGlow = CGColor(red: 1.0, green: 0.80, blue: 0.05, alpha: 0.80)
            let magenta = CGColor(red: 1.0, green: 0.18, blue: 0.92, alpha: 1.0)
            let magentaGlow = CGColor(red: 1.0, green: 0.1, blue: 0.8, alpha: 0.75)
            let red = CGColor(red: 1.0, green: 0.22, blue: 0.18, alpha: 1.0)
            let redGlow = CGColor(red: 1.0, green: 0.12, blue: 0.1, alpha: 0.85)

            // Large BBC cyan meteor (top-left)
            drawShape(32, cx: rect.minX + w * 0.28, cy: rect.minY + h * 0.68, pixel: 11.5, fill: cyan, glow: cyanGlow)
            // Medium cyan meteor (bottom-right)
            drawShape(33, cx: rect.minX + w * 0.77, cy: rect.minY + h * 0.27, pixel: 12.0, fill: cyan, glow: cyanGlow)
            // Small cyan meteor (bottom-left)
            drawShape(34, cx: rect.minX + w * 0.23, cy: rect.minY + h * 0.23, pixel: 12.5, fill: cyan, glow: cyanGlow)
            // Magenta small saucer (top-right)
            drawShape(36, cx: rect.minX + w * 0.72, cy: rect.minY + h * 0.74, pixel: 13.0, fill: magenta, glow: magentaGlow)
            // Player ship (angled up-left towards large meteor, shape 4)
            drawShape(4, cx: rect.minX + w * 0.57, cy: rect.minY + h * 0.43, pixel: 14.5, fill: yellow, glow: yellowGlow)
            // Crisp red laser bolts flying cleanly ahead of the ship nose
            drawShape(35, cx: rect.minX + w * 0.45, cy: rect.minY + h * 0.54, pixel: 10.5, fill: red, glow: redGlow)
            drawShape(35, cx: rect.minX + w * 0.38, cy: rect.minY + h * 0.61, pixel: 12.0, fill: red, glow: redGlow)
        }
    }
}
