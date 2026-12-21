import CoreGraphics
import Foundation

/// High-craft procedural CoreGraphics PBR-style artwork shared between the
/// 2027 Hi-Res sprite atlas and the full-bleed macOS App Icon.
enum HiResArtwork {
    private static let cs = CGColorSpaceCreateDeviceRGB()

    private static func rg(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return CGColor(red: r, green: g, blue: b, alpha: a)
    }

    /// Sleek brushed gunmetal titanium delta starfighter (honouring Neil Raine's triangle+crossbar silhouette).
    /// Drawn nose-up (+Y) inside `rect`.
    static func drawShip(in ctx: CGContext, rect: CGRect, thrusting: Bool) {
        let cx = rect.midX
        let cy = rect.midY
        let s = min(rect.width, rect.height) * 0.44

        ctx.saveGState()
        // Optional twin cyan-white ion thruster cones
        if thrusting {
            for side: CGFloat in [-0.24, 0.24] {
                let nx = cx + side * s
                let ny = cy - s * 0.56
                let outer = CGMutablePath()
                outer.move(to: CGPoint(x: nx - s * 0.14, y: ny))
                outer.addLine(to: CGPoint(x: nx, y: ny - s * 0.72))
                outer.addLine(to: CGPoint(x: nx + s * 0.14, y: ny))
                outer.closeSubpath()
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: s * 0.28, color: rg(0x00D8FF, 0.9))
                ctx.addPath(outer)
                ctx.clip()
                if let g = CGGradient(colorsSpace: cs, colors: [rg(0xFFFFFF, 1), rg(0x28F0FF, 0.95), rg(0x0066FF, 0.0)] as CFArray, locations: [0, 0.38, 1]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: nx, y: ny), end: CGPoint(x: nx, y: ny - s * 0.74), options: [])
                }
                ctx.restoreGState()
            }
        }

        // Main outer delta hull
        let hull = CGMutablePath()
        hull.move(to: CGPoint(x: cx, y: cy + s * 0.98))                 // nose
        hull.addLine(to: CGPoint(x: cx + s * 0.76, y: cy - s * 0.68))  // right wingtip
        hull.addLine(to: CGPoint(x: cx + s * 0.44, y: cy - s * 0.52))  // right notch
        hull.addLine(to: CGPoint(x: cx + s * 0.34, y: cy - s * 0.70))  // right tail fin
        hull.addLine(to: CGPoint(x: cx + s * 0.14, y: cy - s * 0.50))
        hull.addLine(to: CGPoint(x: cx - s * 0.14, y: cy - s * 0.50))
        hull.addLine(to: CGPoint(x: cx - s * 0.34, y: cy - s * 0.70))  // left tail fin
        hull.addLine(to: CGPoint(x: cx - s * 0.44, y: cy - s * 0.52))  // left notch
        hull.addLine(to: CGPoint(x: cx - s * 0.76, y: cy - s * 0.68))  // left wingtip
        hull.closeSubpath()

        ctx.saveGState()
        ctx.addPath(hull)
        ctx.clip()
        if let metal = CGGradient(colorsSpace: cs, colors: [rg(0xDCE6F2), rg(0x7C8FA6), rg(0x364458), rg(0x1B2330)] as CFArray, locations: [0, 0.34, 0.72, 1]) {
            ctx.drawLinearGradient(metal, start: CGPoint(x: cx - s * 0.65, y: cy + s * 0.65), end: CGPoint(x: cx + s * 0.65, y: cy - s * 0.65), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }

        // Right-side hull shadow facet for crisp 3D keel crease
        let rightShadow = CGMutablePath()
        rightShadow.move(to: CGPoint(x: cx, y: cy + s * 0.98))
        rightShadow.addLine(to: CGPoint(x: cx + s * 0.78, y: cy - s * 0.70))
        rightShadow.addLine(to: CGPoint(x: cx, y: cy - s * 0.62))
        rightShadow.closeSubpath()
        ctx.setFillColor(rg(0x0D1522, 0.46))
        ctx.addPath(rightShadow)
        ctx.fillPath()

        // Signature BBC yellow-gold wing accent stripes (honouring classic yellow ship)
        for sign: CGFloat in [-1, 1] {
            let stripe = CGMutablePath()
            stripe.move(to: CGPoint(x: cx + sign * s * 0.19, y: cy + s * 0.25))
            stripe.addLine(to: CGPoint(x: cx + sign * s * 0.60, y: cy - s * 0.56))
            stripe.addLine(to: CGPoint(x: cx + sign * s * 0.45, y: cy - s * 0.52))
            stripe.addLine(to: CGPoint(x: cx + sign * s * 0.14, y: cy + s * 0.06))
            stripe.closeSubpath()
            ctx.setFillColor(rg(sign < 0 ? 0xFFE24A : 0xD89B18, 0.92))
            ctx.addPath(stripe)
            ctx.fillPath()
        }

        // Recessed panel seams & centre spine
        ctx.setStrokeColor(rg(0x0C121C, 0.68))
        ctx.setLineWidth(max(1.0, s * 0.032))
        ctx.move(to: CGPoint(x: cx, y: cy + s * 0.95))
        ctx.addLine(to: CGPoint(x: cx, y: cy - s * 0.50))
        ctx.strokePath()
        ctx.move(to: CGPoint(x: cx - s * 0.58, y: cy - s * 0.28))
        ctx.addLine(to: CGPoint(x: cx + s * 0.58, y: cy - s * 0.28))
        ctx.strokePath()

        ctx.restoreGState()

        // Metallic hull rim highlight (left lit, right cool cyan bounce)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(max(1.2, s * 0.045))
        ctx.setStrokeColor(rg(0xA6D8FF, 0.72))
        ctx.addPath(hull)
        ctx.strokePath()

        // Warm amber-gold canopy glass with specular glint
        let canopy = CGRect(x: cx - s * 0.14, y: cy - s * 0.10, width: s * 0.28, height: s * 0.52)
        let canopyPath = CGPath(ellipseIn: canopy, transform: nil)
        ctx.saveGState()
        ctx.addPath(canopyPath)
        ctx.clip()
        if let cg = CGGradient(colorsSpace: cs, colors: [rg(0xFFF3B0), rg(0xFF9C1A), rg(0x521C04)] as CFArray, locations: [0, 0.45, 1]) {
            ctx.drawRadialGradient(cg, startCenter: CGPoint(x: cx - s * 0.05, y: cy + s * 0.24), startRadius: 1, endCenter: CGPoint(x: cx, y: cy + s * 0.12), endRadius: s * 0.32, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        ctx.restoreGState()
        ctx.setStrokeColor(rg(0x302010, 0.85))
        ctx.setLineWidth(max(1.0, s * 0.028))
        ctx.addPath(canopyPath)
        ctx.strokePath()

        // Twin glowing cyan thruster nozzles
        for side: CGFloat in [-0.24, 0.24] {
            let r = CGRect(x: cx + side * s - s * 0.09, y: cy - s * 0.60, width: s * 0.18, height: s * 0.14)
            ctx.setFillColor(rg(0x1E2634))
            ctx.fill(r)
            ctx.setFillColor(rg(thrusting ? 0x9EFFFF : 0x00B8E6, 0.95))
            ctx.fill(r.insetBy(dx: s * 0.03, dy: s * 0.03))
        }

        // Nose laser emitter tip
        ctx.setFillColor(rg(0xFFFFFF, 0.9))
        ctx.fillEllipse(in: CGRect(x: cx - s * 0.05, y: cy + s * 0.86, width: s * 0.10, height: s * 0.10))
        ctx.restoreGState()
    }

    /// 3D-shaded jagged rocky asteroid with craters, sunlit bevels, and subtle glowing cyan mineral veins.
    static func drawAsteroid(in ctx: CGContext, rect: CGRect, variant: Int) {
        let cx = rect.midX
        let cy = rect.midY
        let rad = min(rect.width, rect.height) * 0.42
        let seedBase = UInt64(variant &* 97 + 13)
        var rng = seedBase &* 6364136223846793005 &+ 1442695040888963407
        func nextF() -> CGFloat {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((rng >> 33) & 0xFFFF) / CGFloat(0xFFFF)
        }

        let verts = 13
        var pts: [CGPoint] = []
        for i in 0..<verts {
            let a = (CGFloat(i) / CGFloat(verts)) * 2.0 * .pi
            let rMul = 0.72 + nextF() * 0.34
            pts.append(CGPoint(x: cx + cos(a) * rad * rMul, y: cy + sin(a) * rad * rMul))
        }

        let poly = CGMutablePath()
        poly.move(to: pts[0])
        for p in pts.dropFirst() { poly.addLine(to: p) }
        poly.closeSubpath()

        ctx.saveGState()
        ctx.addPath(poly)
        ctx.clip()

        // Core directional rocky lighting (sun from top-left)
        if let rockGrad = CGGradient(
            colorsSpace: cs,
            colors: [rg(0xA4B4C6), rg(0x5E6C7D), rg(0x2D3847), rg(0x141A24)] as CFArray,
            locations: [0.0, 0.34, 0.72, 1.0]
        ) {
            ctx.drawRadialGradient(
                rockGrad,
                startCenter: CGPoint(x: cx - rad * 0.38, y: cy + rad * 0.36),
                startRadius: rad * 0.05,
                endCenter: CGPoint(x: cx + rad * 0.14, y: cy - rad * 0.12),
                endRadius: rad * 1.18,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // Rocky surface facets
        for i in 0..<6 {
            let ang = (CGFloat(i) / 6.0) * 2.0 * .pi + nextF() * 0.5
            let fr = rad * (0.28 + nextF() * 0.32)
            let fc = CGPoint(x: cx + cos(ang) * rad * 0.35, y: cy + sin(ang) * rad * 0.35)
            let shade: CGFloat = (cos(ang - 2.3) > 0) ? 0.14 : -0.18
            ctx.setFillColor(shade > 0 ? rg(0xC2D8EE, shade) : rg(0x0B1018, -shade * 1.4))
            ctx.fillEllipse(in: CGRect(x: fc.x - fr, y: fc.y - fr * 0.82, width: fr * 2, height: fr * 1.64))
        }

        // Glowing cyan mineral fissures (homage to classic BBC cyan meteors!)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for _ in 0..<3 {
            let startA = nextF() * 2.0 * .pi
            var px = cx + cos(startA) * rad * 0.15
            var py = cy + sin(startA) * rad * 0.15
            let vein = CGMutablePath()
            vein.move(to: CGPoint(x: px, y: py))
            for _ in 0..<4 {
                px += (nextF() - 0.5) * rad * 0.45
                py += (nextF() - 0.5) * rad * 0.45
                vein.addLine(to: CGPoint(x: px, y: py))
            }
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: rad * 0.14, color: rg(0x00F0FF, 0.85))
            ctx.setStrokeColor(rg(0x4CF4FF, 0.65))
            ctx.setLineWidth(max(1.2, rad * 0.04))
            ctx.addPath(vein)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Impact craters — well-spaced non-overlapping shaded bowls with gentle rim highlights
        var craters: [(CGPoint, CGFloat)] = []
        for _ in 0..<40 {
            if craters.count >= 5 { break }
            let cr = rad * (0.10 + nextF() * 0.13)
            let ca = nextF() * 2.0 * .pi
            let cd = rad * (0.14 + nextF() * 0.50)
            let cc = CGPoint(x: cx + cos(ca) * cd, y: cy + sin(ca) * cd)
            let overlaps = craters.contains { hypot($0.0.x - cc.x, $0.0.y - cc.y) < ($0.1 + cr) * 1.22 }
            if !overlaps { craters.append((cc, cr)) }
        }
        for (cc, cr) in craters {
            let cRect = CGRect(x: cc.x - cr, y: cc.y - cr, width: cr * 2, height: cr * 2)
            // Soft outer depression lip
            ctx.saveGState()
            ctx.addEllipse(in: cRect)
            ctx.clip()
            if let cg = CGGradient(
                colorsSpace: cs,
                colors: [rg(0x0D131D, 0.72), rg(0x283444, 0.55), rg(0x8FA6BE, 0.42)] as CFArray,
                locations: [0.0, 0.58, 1.0]
            ) {
                ctx.drawLinearGradient(
                    cg,
                    start: CGPoint(x: cc.x - cr * 0.75, y: cc.y + cr * 0.75),
                    end: CGPoint(x: cc.x + cr * 0.75, y: cc.y - cr * 0.75),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }
            ctx.restoreGState()
            // Subtle sunlit bottom-right rim arc
            ctx.setStrokeColor(rg(0xA6C0D8, 0.28))
            ctx.setLineWidth(max(0.8, cr * 0.12))
            ctx.addArc(center: cc, radius: cr * 0.96, startAngle: -1.65, endAngle: -0.15, clockwise: false)
            ctx.strokePath()
        }

        // Subtle rocky grit speckles for tactile stone realism
        for _ in 0..<26 {
            let ga = nextF() * 2.0 * .pi
            let gd = rad * sqrt(nextF()) * 0.88
            let gs = rad * (0.015 + nextF() * 0.025)
            ctx.setFillColor(nextF() > 0.5 ? rg(0xC2D4E6, 0.16) : rg(0x0B1018, 0.28))
            ctx.fillEllipse(in: CGRect(x: cx + cos(ga) * gd - gs, y: cy + sin(ga) * gd - gs, width: gs * 2, height: gs * 2))
        }

        ctx.restoreGState()

        // Crisp subtle cyan rim edge (refined, not chunky)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(max(1.2, rad * 0.030))
        ctx.setStrokeColor(rg(0x66EAFF, 0.52))
        ctx.addPath(poly)
        ctx.strokePath()
    }

    /// Armoured crimson dreadnought saucer (Large) or obsidian-magenta interceptor (Small).
    static func drawSaucer(in ctx: CGContext, rect: CGRect, small: Bool) {
        let cx = rect.midX
        let cy = rect.midY
        let hw = rect.width * 0.44
        let hh = rect.height * 0.36

        let accent = small ? rg(0xFF28EC) : rg(0xFF3328)
        let darkBody = small ? rg(0x2A0B38) : rg(0x3B1012)
        let midBody = small ? rg(0x70208C) : rg(0x9A2A24)
        let hiBody = small ? rg(0xE892FF) : rg(0xFF9480)

        // Reactor underglow halo
        ctx.saveGState()
        if let g = CGGradient(colorsSpace: cs, colors: [accent, rg(0x000000, 0)] as CFArray, locations: [0, 1]) {
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: cx, y: cy - hh * 0.35), startRadius: 2, endCenter: CGPoint(x: cx, y: cy - hh * 0.35), endRadius: hw * 0.85, options: [.drawsBeforeStartLocation])
        }
        ctx.restoreGState()

        // Dome cupola
        let domeRect = CGRect(x: cx - hw * 0.42, y: cy - hh * 0.05, width: hw * 0.84, height: hh * 1.15)
        let domePath = CGPath(ellipseIn: domeRect, transform: nil)
        ctx.saveGState()
        ctx.addPath(domePath)
        ctx.clip()
        if let dg = CGGradient(colorsSpace: cs, colors: [rg(0xFFFFFF), hiBody, accent, darkBody] as CFArray, locations: [0, 0.28, 0.65, 1]) {
            ctx.drawRadialGradient(dg, startCenter: CGPoint(x: cx - hw * 0.14, y: cy + hh * 0.62), startRadius: 1, endCenter: CGPoint(x: cx, y: cy + hh * 0.35), endRadius: hw * 0.52, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        ctx.restoreGState()

        // Lower bevelled metallic hull ring
        let hullPath = CGMutablePath()
        hullPath.move(to: CGPoint(x: cx - hw, y: cy))
        hullPath.addLine(to: CGPoint(x: cx - hw * 0.56, y: cy + hh * 0.34))
        hullPath.addLine(to: CGPoint(x: cx + hw * 0.56, y: cy + hh * 0.34))
        hullPath.addLine(to: CGPoint(x: cx + hw, y: cy))
        hullPath.addLine(to: CGPoint(x: cx + hw * 0.64, y: cy - hh * 0.68))
        hullPath.addLine(to: CGPoint(x: cx - hw * 0.64, y: cy - hh * 0.68))
        hullPath.closeSubpath()

        ctx.saveGState()
        ctx.addPath(hullPath)
        ctx.clip()
        if let bg = CGGradient(colorsSpace: cs, colors: [hiBody, midBody, darkBody] as CFArray, locations: [0, 0.45, 1]) {
            ctx.drawLinearGradient(bg, start: CGPoint(x: cx - hw * 0.5, y: cy + hh * 0.4), end: CGPoint(x: cx + hw * 0.5, y: cy - hh * 0.7), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        // Dark equator slot
        ctx.setFillColor(rg(0x0D0A14, 0.85))
        ctx.fill(CGRect(x: cx - hw, y: cy - hh * 0.12, width: hw * 2, height: hh * 0.24))
        ctx.restoreGState()

        ctx.setStrokeColor(hiBody)
        ctx.setLineWidth(max(1.2, rect.height * 0.032))
        ctx.setLineJoin(.round)
        ctx.addPath(hullPath)
        ctx.strokePath()

        // Glowing sensor ports across equator
        let portCount = small ? 3 : 5
        for i in 0..<portCount {
            let t = portCount == 1 ? 0 : (CGFloat(i) / CGFloat(portCount - 1)) * 2.0 - 1.0
            let px = cx + t * hw * 0.62
            let pr = hh * 0.14
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: pr * 2.2, color: accent)
            ctx.setFillColor(rg(0xFFFFFF, 0.96))
            ctx.fillEllipse(in: CGRect(x: px - pr, y: cy - pr, width: pr * 2, height: pr * 2))
            ctx.restoreGState()
        }
    }

    static func drawBolt(in ctx: CGContext, rect: CGRect, core: CGColor, halo: CGColor) {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) * 0.44
        if let g = CGGradient(colorsSpace: cs, colors: [core, halo, rg(0x000000, 0)] as CFArray, locations: [0, 0.22, 1]) {
            ctx.drawRadialGradient(g, startCenter: c, startRadius: 0.5, endCenter: c, endRadius: r, options: [.drawsBeforeStartLocation])
        }
        // Tight white-hot plasma pinpoint core
        let cr = r * 0.28
        ctx.setFillColor(core)
        ctx.fillEllipse(in: CGRect(x: c.x - cr, y: c.y - cr, width: cr * 2, height: cr * 2))
    }

    static func drawDebris(in ctx: CGContext, rect: CGRect, index: Int) {
        let cx = rect.midX, cy = rect.midY
        let s = min(rect.width, rect.height) * 0.36
        let p = CGMutablePath()
        let ang = CGFloat(index) * 1.1
        p.move(to: CGPoint(x: cx - cos(ang) * s, y: cy - sin(ang) * s))
        p.addLine(to: CGPoint(x: cx + cos(ang + 0.8) * s * 0.5, y: cy + sin(ang + 0.8) * s * 0.7))
        p.addLine(to: CGPoint(x: cx + cos(ang) * s, y: cy + sin(ang) * s))
        p.closeSubpath()
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: s * 0.3, color: rg(0xFF8822, 0.85))
        ctx.setFillColor(rg(0xD2DDE8))
        ctx.addPath(p)
        ctx.fillPath()
        ctx.setStrokeColor(rg(0xFFB444, 0.95))
        ctx.setLineWidth(max(1.2, s * 0.14))
        ctx.addPath(p)
        ctx.strokePath()
        ctx.restoreGState()
    }
}
