import AppKit
import CoreGraphics
import CoreText
import Metal
import MeteorsCore
import simd

struct AtlasRect {
    let px: CGRect
    let uv: SIMD4<Float>
}

enum FontStyle: CaseIterable {
    case body, micro, mono, title, display

    var pixelSize: Int {
        switch self {
        case .body: return 36
        case .micro: return 32
        case .mono: return 28
        case .title: return 48
        case .display: return 72
        }
    }

    var ctFont: CTFont {
        switch self {
        case .body: return CTFontCreateWithName("HelveticaNeue-Medium" as CFString, CGFloat(pixelSize), nil)
        case .micro: return CTFontCreateWithName("Menlo-Bold" as CFString, CGFloat(pixelSize), nil)
        case .mono: return CTFontCreateWithName("Menlo-Bold" as CFString, CGFloat(pixelSize), nil)
        case .title: return CTFontCreateWithName("HelveticaNeue-Bold" as CFString, CGFloat(pixelSize), nil)
        case .display: return CTFontCreateWithName("HelveticaNeue-CondensedBlack" as CFString, CGFloat(pixelSize), nil)
        }
    }
}

struct GlyphEntry {
    let rect: AtlasRect
    let cell: CGSize
    let advance: CGFloat
    let pad: CGFloat
    let descentPad: CGFloat
}

final class Atlas {
    let texture: MTLTexture
    let width = 2048
    let height = 2048
    private var entries: [String: AtlasRect] = [:]
    var glyphs: [FontStyle: [Character: GlyphEntry]] = [:]

    private var curX = 2
    private var curY = 2
    private var rowH = 0
    private var buf: [UInt8]

    init?(device: MTLDevice) {
        buf = [UInt8](repeating: 0, count: width * height * 4)

        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm_srgb,
            width: width, height: height, mipmapped: false
        )
        desc.usage = [.shaderRead]
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        self.texture = tex

        packSolid(name: "white", w: 16, h: 16, r: 255, g: 255, b: 255, a: 255)
        packDot(name: "dot", size: 64)

        // Pack all 43 white-mask shapes from MeteorsShapesData (tinted at draw time for exact BBC colours)
        for shape in MeteorsShapesData.all {
            packShape(name: "shape_\(shape.id)", shape: shape)
        }

        // Pack BBC UDG 224 spare-ship icon (8×8)
        packGlyphBitmap(name: "spare_ship", rows: MeteorsShapesData.spareShipGlyph)

        // Pack font glyphs for shared BBCFrame, Batch, overlays, and UI
        let chars = " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~·✕○□△←→↑↓⌃⌘"
        for style in FontStyle.allCases {
            var table: [Character: GlyphEntry] = [:]
            let font = style.ctFont
            for ch in chars {
                table[ch] = packGlyph(ch, font: font)
            }
            glyphs[style] = table
        }

        tex.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: buf, bytesPerRow: width * 4)
    }

    func rect(_ name: String) -> AtlasRect {
        entries[name] ?? entries["white"]!
    }

    private func alloc(w: Int, h: Int) -> (Int, Int) {
        if curX + w + 4 > width {
            curX = 2
            curY += rowH + 4
            rowH = 0
        }
        let x = curX, y = curY
        curX += w + 4
        if h > rowH { rowH = h }
        return (x, y)
    }

    private func register(name: String, x: Int, y: Int, w: Int, h: Int) -> AtlasRect {
        let fx = Float(width), fy = Float(height)
        let r = AtlasRect(
            px: CGRect(x: x, y: y, width: w, height: h),
            uv: SIMD4(Float(x) / fx, Float(y) / fy, Float(x + w) / fx, Float(y + h) / fy)
        )
        if !name.isEmpty { entries[name] = r }
        return r
    }

    private func packSolid(name: String, w: Int, h: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        let (ox, oy) = alloc(w: w, h: h)
        for y in 0..<h {
            for x in 0..<w {
                let i = ((oy + y) * width + (ox + x)) * 4
                buf[i] = r; buf[i + 1] = g; buf[i + 2] = b; buf[i + 3] = a
            }
        }
        _ = register(name: name, x: ox, y: oy, w: w, h: h)
    }

    private func packDot(name: String, size: Int) {
        let (ox, oy) = alloc(w: size, h: size)
        let c = Float(size - 1) * 0.5
        for y in 0..<size {
            for x in 0..<size {
                let dx = (Float(x) - c) / c, dy = (Float(y) - c) / c
                let d2 = dx * dx + dy * dy
                let a = UInt8(max(0, min(255, expf(-d2 * 4.5) * 255)))
                let i = ((oy + y) * width + (ox + x)) * 4
                buf[i] = a; buf[i + 1] = a; buf[i + 2] = a; buf[i + 3] = a
            }
        }
        _ = register(name: name, x: ox, y: oy, w: size, h: size)
    }

    private func packShape(name: String, shape: MeteorsShape) {
        let w = shape.width
        let h = shape.height
        let (ox, oy) = alloc(w: w, h: h)
        for p in shape.points {
            let sx = p.x - shape.minX
            // Top-down bitmap row (shape Y is up)
            let sy = shape.maxY - p.y
            guard sx >= 0, sx < w, sy >= 0, sy < h else { continue }
            let i = ((oy + sy) * width + (ox + sx)) * 4
            buf[i] = 255; buf[i + 1] = 255; buf[i + 2] = 255; buf[i + 3] = 255
        }
        _ = register(name: name, x: ox, y: oy, w: w, h: h)
    }

    private func packGlyphBitmap(name: String, rows: [UInt8]) {
        let w = 8, h = rows.count
        let (ox, oy) = alloc(w: w, h: h)
        for (sy, byte) in rows.enumerated() {
            for sx in 0..<8 {
                if ((byte >> (7 - sx)) & 1) != 0 {
                    let i = ((oy + sy) * width + (ox + sx)) * 4
                    buf[i] = 255; buf[i + 1] = 255; buf[i + 2] = 255; buf[i + 3] = 255
                }
            }
        }
        _ = register(name: name, x: ox, y: oy, w: w, h: h)
    }

    private func packGlyph(_ ch: Character, font: CTFont) -> GlyphEntry {
        let s = String(ch)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
        var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
        let adv = max(4, CTLineGetTypographicBounds(line, &asc, &desc, &lead))
        let pad: CGFloat = 3
        let descPad = ceil(desc) + pad
        let gw = Int(ceil(adv + pad * 2))
        let gh = Int(ceil(asc + desc + pad * 2))
        let (ox, oy) = alloc(w: max(1, gw), h: max(1, gh))

        let cs = CGColorSpaceCreateDeviceRGB()
        var cell = [UInt8](repeating: 0, count: gw * gh * 4)
        if let ctx = CGContext(
            data: &cell, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: gw * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.setShouldAntialias(true)
            ctx.setAllowsFontSmoothing(false)
            ctx.textPosition = CGPoint(x: pad, y: descPad)
            CTLineDraw(line, ctx)
            for y in 0..<gh {
                for x in 0..<gw {
                    let si = (y * gw + x) * 4
                    let di = ((oy + y) * width + (ox + x)) * 4
                    buf[di] = cell[si]; buf[di + 1] = cell[si + 1]; buf[di + 2] = cell[si + 2]; buf[di + 3] = cell[si + 3]
                }
            }
        }
        let r = register(name: "", x: ox, y: oy, w: gw, h: gh)
        return GlyphEntry(rect: r, cell: CGSize(width: gw, height: gh), advance: adv, pad: pad, descentPad: descPad)
    }
}
