import AppleShims
import BBCFrame
import MeteorsCore

/// What the page and the tests ask of this game (see BBCGameKit/Web/Sources/Game/WebMain.swift).
extension WebGame {
    /// True while a name is being typed, when the number keys are part of it and not function keys.
    var isTyping: Bool { scene.game.mode == .highScoreEntry }

    /// This game's name for it.
    func toggleFullScreen() { toggleFullscreen() }

    /// Backspace, held down while typing a name.
    func keyRepeated(_ code: UInt16) { if code == 51 { input.keyDown(code, characters: nil, isRepeat: true) } }

    func testState(_ which: Int32) -> Double {
        let g = scene.game
        switch which {
        case 0: return Double(g.score)
        case 1: return Double(g.lives)
        case 2: return Double(g.sheet)
        case 3: return Double(g.meteors.count)
        case 4:
            switch g.mode {
            case .title: return 0
            case .playing, .paused: return 1
            case .highScoreEntry: return 2
            case .gameOver: return 3
            }
        case 6: return g.mode == .paused ? 1 : 0
        default: return Double((64 - g.ship.shipShape) & 63)      // how far the ship has turned clockwise, in 64ths, as the arrows turn it
        }
    }

    /// 0 adds points, 1 loses the last ship, 2 sets the spare ships, 3 clears the meteors, 4 sends a saucer (1 small), 5 takes it away.
    func testSet(_ which: Int32, _ value: Int) {
        let g = scene.game
        switch which {
        case 0: g.addScore(value)
        case 1: g.lives = 0; g.killShip()
        case 2: g.lives = value
        case 3: g.meteors.removeAll()
        case 4: g.spawnSaucer(kind: value == 1 ? .small : .large)
        default: g.saucer = nil
        }
    }
}

// This game's names for what the shared code calls something else.

typealias TerrainUniforms = BackdropUniforms
typealias Glyph = GlyphEntry

extension AtlasRect {
    init(uv: SIMD4<Float>, pixelSize: CGSize) { self.init(px: CGRect(origin: .zero, size: pixelSize), uv: uv) }
    var pixelSize: CGSize { px.size }
}
extension GlyphEntry {
    init(rect: AtlasRect, advance: CGFloat, cell: CGSize, descentPad: CGFloat, pad: CGFloat) {
        self.init(rect: rect, cell: cell, advance: advance, pad: pad, descentPad: descentPad)
    }
}
extension FontStyle {
    /// As Export.swift numbers them.
    init?(rawValue: Int) { self = Self.allCases[rawValue] }
}

extension CompositeUniforms {
    /// Which picture, and whether it glows.
    var a: SIMD4<Float> { game.scene.displayMode == .modern ? SIMD4(0, shake.z, 0, 1) : SIMD4(2, 0, 0, 1) }
}
extension FrameData {
    var terrain: BackdropUniforms? { backdrop }
    var twist: SIMD4<Float> { composite.shake }
}

extension GameScene {
    /// init does this already.
    func restoreDisplayMode() {}

    /// Also builds the frame. The Mac's window lets no more than a 20th of a second go by at once.
    func update(dt: Double, viewPoints: CGSize, pixelHeight: CGFloat) { update(dt: min(0.05, dt), into: MeteorsWeb.game.frame) }

    /// Turns what this game's own renderer is given into what the shared one is.
    func buildFrame(_ f: FrameData) {
        // Light is added to what is behind it: with no alpha, that is what the shared renderer does.
        f.world += f.worldAdditive.map { var s = $0; s.color.w = 0; return s }
        f.worldAdditive.removeAll(keepingCapacity: true)
        // Its positions run from a corner of the picture, and the shared ones from the middle.
        let w = Float(max(1, hostViewSize.width)), h = Float(max(1, hostViewSize.height))
        f.worldXform = SIMD4(Self.picW / 2, Self.picH / 2, 2 / Self.picW, 2 / Self.picH)
        f.hudXform = f.worldXform
        f.overlayXform = SIMD4(w / 2, h / 2, 2 / w, 2 / h)
    }
}

extension AudioEngine {
    /// init does this already.
    func start() {}
}

extension InputManager {
    /// The mouse never plays this game.
    func mouseMoved(to p: CGPoint, delta: Double) {}
    func mouseButton(_ which: Int, down: Bool) {}
}
