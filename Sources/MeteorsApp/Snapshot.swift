import BBCFrame
import CoreGraphics
import Foundation
import ImageIO
import Metal
import MeteorsCore
import UniformTypeIdentifiers

enum SnapshotRunner {
    static func run(outputDir: URL) {
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        guard let device = MTLCreateSystemDefaultDevice(),
              let renderer = Renderer(device: device) else {
            fputs("SnapshotRunner: Metal unavailable\n", stderr)
            exit(1)
        }

        let w = 2048, h = 1664
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: renderer.outputFormat, width: w, height: h, mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared
        guard let target = device.makeTexture(descriptor: desc) else { exit(1) }

        let viewSize = FrameLayout.logical
        let layout = FrameLayout.fit(viewSize)
        let input = InputManager()
        let audio = AudioEngine()
        audio.enabled = false
        audio.musicEnabled = false

        let shots: [(String, DisplayMode, (GameScene) -> Void)] = [
            ("00_title.png", .modern, { sc in
                sc.game.meteors = [
                    MeteorState(id: 1, size: .large, x: 52, y: 196, vx: 0, vy: 0),
                    MeteorState(id: 2, size: .large, x: 274, y: 30, vx: 0, vy: 0),
                    MeteorState(id: 3, size: .medium, x: 278, y: 204, vx: 0, vy: 0),
                    MeteorState(id: 4, size: .small, x: 40, y: 28, vx: 0, vy: 0),
                ]
                sc.game.spawnSaucer(kind: .small, silent: true)
                sc.game.saucer?.x = 126
                sc.game.saucer?.y = 204
            }),
            ("01_gameplay_hires.png", .modern, { sc in
                sc.game.startNewGame()
                sc.game.addScore(1420)
                sc.game.ship = ShipState(active: true, x: 162, y: 118, vx: 0.4, vy: 0.2, shipShape: 12, thrusting: true)
                sc.game.meteors = [
                    MeteorState(id: 1, size: .large, x: 76, y: 174, vx: 0, vy: 0),
                    MeteorState(id: 2, size: .large, x: 256, y: 158, vx: 0, vy: 0),
                    MeteorState(id: 3, size: .medium, x: 88, y: 66, vx: 0, vy: 0),
                    MeteorState(id: 4, size: .medium, x: 240, y: 72, vx: 0, vy: 0),
                    MeteorState(id: 5, size: .small, x: 182, y: 186, vx: 0, vy: 0),
                ]
                sc.game.bullets = [
                    BulletState(x: 128, y: 136, vx: 0, vy: 0, life: 30, fromSaucer: false),
                    BulletState(x: 102, y: 156, vx: 0, vy: 0, life: 20, fromSaucer: false),
                ]
                let (sx, sy) = sc.toScreen(sc.game.ship.x, sc.game.ship.y)
                sc.vfx.spawnThruster(x: sx, y: sy, angleRad: Float(sc.game.ship.shipShape) * (.pi / 32.0))
                sc.vfx.update(dt: 0.04, game: sc.game, toScreen: sc.toScreen)
            }),
            ("02_saucer_hires.png", .modern, { sc in
                sc.game.startNewGame()
                sc.game.sheet = 3
                sc.game.addScore(6450)
                sc.game.ship = ShipState(active: true, x: 196, y: 92, vx: 0, vy: 0, shipShape: 18, thrusting: true)
                sc.game.spawnSaucer(kind: .small, silent: true)
                sc.game.saucer?.x = 96
                sc.game.saucer?.y = 178
                sc.game.meteors = [
                    MeteorState(id: 1, size: .large, x: 258, y: 174, vx: 0, vy: 0),
                    MeteorState(id: 2, size: .medium, x: 66, y: 74, vx: 0, vy: 0),
                    MeteorState(id: 3, size: .small, x: 154, y: 188, vx: 0, vy: 0),
                ]
                sc.game.bullets = [
                    BulletState(x: 132, y: 150, vx: 0, vy: 0, life: 30, fromSaucer: true),
                    BulletState(x: 218, y: 118, vx: 0, vy: 0, life: 30, fromSaucer: false),
                ]
            }),
            ("03_explosion_hires.png", .modern, { sc in
                sc.game.startNewGame()
                sc.game.sheet = 2
                sc.game.addScore(3280)
                sc.game.ship = ShipState(active: true, x: 192, y: 100, vx: 0, vy: 0, shipShape: 10, thrusting: true)
                sc.game.meteors = [
                    MeteorState(id: 2, size: .large, x: 262, y: 168, vx: 0, vy: 0),
                    MeteorState(id: 3, size: .medium, x: 104, y: 146, vx: 0, vy: 0),
                    MeteorState(id: 4, size: .medium, x: 122, y: 166, vx: 0, vy: 0),
                    MeteorState(id: 5, size: .small, x: 74, y: 72, vx: 0, vy: 0),
                ]
                let (ex, ey) = sc.toScreen(116, 158)
                sc.vfx.spawnExplosion(x: ex, y: ey, style: .meteor(24))
                let (sx, sy) = sc.toScreen(242, 72)
                sc.vfx.spawnExplosion(x: sx, y: sy, style: .saucer(small: false))
                sc.vfx.update(dt: 0.14, game: sc.game, toScreen: sc.toScreen)
            }),
            ("04_high_scores.png", .modern, { $0.game.subPage = .highScores }),
            ("05_controls.png", .modern, { $0.game.subPage = .controls }),
            ("06_briefing.png", .modern, { $0.game.subPage = .briefing }),
            ("08_title_bbc.png", .micro, { _ in }),
            ("07_bbc_micro.png", .micro, { sc in
                sc.game.startNewGame()
                sc.game.addScore(1420)
                sc.game.ship = ShipState(active: true, x: 162, y: 118, vx: 0.4, vy: 0.2, shipShape: 8, thrusting: true)
                sc.game.meteors = [
                    MeteorState(id: 1, size: .large, x: 76, y: 174, vx: 0, vy: 0),
                    MeteorState(id: 2, size: .large, x: 256, y: 160, vx: 0, vy: 0),
                    MeteorState(id: 3, size: .medium, x: 88, y: 66, vx: 0, vy: 0),
                    MeteorState(id: 4, size: .small, x: 182, y: 186, vx: 0, vy: 0),
                ]
                sc.game.bullets = [
                    BulletState(x: 128, y: 136, vx: 0, vy: 0, life: 30, fromSaucer: false),
                ]
            }),
        ]

        let frame = FrameData()
        let tmpURL = outputDir.appendingPathComponent(".snap_hs.json")
        for (name, mode, setup) in shots {
            let hs = MeteorsHighScoreStore(fileURL: tmpURL)
            let game = MeteorsGame(highScores: hs)
            let scene = GameScene(renderer: renderer, audio: audio, input: input, game: game)
            scene.hostViewSize = viewSize
            scene.stripRect = layout.strip
            scene.controllerSession.selectMode(.keys)
            scene.displayMode = mode
            scene.animTime = 1.4
            setup(scene)

            scene.buildFrame(into: frame)
            frame.picturePx = layout.picturePixels(viewSize: viewSize, targetWidth: w, targetHeight: h)

            guard let cb = renderer.queue.makeCommandBuffer() else { continue }
            renderer.render(frame: frame, to: target, commandBuffer: cb, useSemaphore: false)
            cb.commit()
            cb.waitUntilCompleted()

            saveTexture(target, to: outputDir.appendingPathComponent(name))
            print("  snapshot: \(name)")
        }
        try? FileManager.default.removeItem(at: tmpURL)
    }

    private static func saveTexture(_ tex: MTLTexture, to url: URL) {
        let w = tex.width, h = tex.height
        var bgra = [UInt8](repeating: 0, count: w * h * 4)
        tex.getBytes(&bgra, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        var rgba = [UInt8](repeating: 255, count: w * h * 4)
        for i in stride(from: 0, to: bgra.count, by: 4) {
            rgba[i] = bgra[i + 2]; rgba[i + 1] = bgra[i + 1]; rgba[i + 2] = bgra[i]; rgba[i + 3] = 255
        }
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let img = CGImage(
                width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                space: cs, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
    }
}
