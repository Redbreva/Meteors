import Metal
import MetalKit
import simd

struct SpriteInstance {
    var posSize: SIMD4<Float>
    var uv: SIMD4<Float>
    var color: SIMD4<Float>
    var extra: SIMD4<Float>
}

final class FrameData {
    var clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
    var world: [SpriteInstance] = []
    var hud: [SpriteInstance] = []
    var hudSprites: [SpriteInstance] = []
    var overlay: [SpriteInstance] = []
    var worldXform = SIMD4<Float>(0, 0, 1.0 / 1024.0, 1.0 / 768.0)
    var hudXform = SIMD4<Float>(0, 0, 1.0 / 1024.0, 1.0 / 768.0)
    var overlayXform = SIMD4<Float>(0, 0, 1.0 / 1024.0, 1.0 / 832.0)
    var picturePx = SIMD4<Float>(0, 0, 1024, 768)

    func reset() {
        world.removeAll(keepingCapacity: true)
        hud.removeAll(keepingCapacity: true)
        hudSprites.removeAll(keepingCapacity: true)
        overlay.removeAll(keepingCapacity: true)
    }
}

final class Renderer {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let atlas: Atlas
    let outputFormat: MTLPixelFormat = .bgra8Unorm_srgb

    private let spritePSO: MTLRenderPipelineState
    private let nearestSampler: MTLSamplerState
    private let linearSampler: MTLSamplerState

    private let maxInstances = 16_000
    private let frameSemaphore = DispatchSemaphore(value: 3)
    private var buffers: [MTLBuffer] = []
    private var bufferIdx = 0

    init?(device: MTLDevice) {
        self.device = device
        guard let queue = device.makeCommandQueue(),
              let atlas = Atlas(device: device),
              let lib = try? device.makeLibrary(source: Shaders.source, options: nil) else {
            return nil
        }
        self.queue = queue
        self.atlas = atlas

        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: "sprite_vert")
        d.fragmentFunction = lib.makeFunction(name: "sprite_frag")
        let att = d.colorAttachments[0]!
        att.pixelFormat = outputFormat
        att.isBlendingEnabled = true
        att.rgbBlendOperation = .add
        att.alphaBlendOperation = .add
        att.sourceRGBBlendFactor = .one
        att.destinationRGBBlendFactor = .oneMinusSourceAlpha
        att.sourceAlphaBlendFactor = .one
        att.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pso = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
        self.spritePSO = pso

        let ns = MTLSamplerDescriptor()
        ns.minFilter = .nearest; ns.magFilter = .nearest
        ns.sAddressMode = .clampToEdge; ns.tAddressMode = .clampToEdge
        let ls = MTLSamplerDescriptor()
        ls.minFilter = .linear; ls.magFilter = .linear
        ls.sAddressMode = .clampToEdge; ls.tAddressMode = .clampToEdge
        guard let nSamp = device.makeSamplerState(descriptor: ns),
              let lSamp = device.makeSamplerState(descriptor: ls) else { return nil }
        self.nearestSampler = nSamp
        self.linearSampler = lSamp

        let stride = MemoryLayout<SpriteInstance>.stride
        for _ in 0..<3 {
            guard let b = device.makeBuffer(length: maxInstances * stride, options: .storageModeShared) else { return nil }
            buffers.append(b)
        }
    }

    func render(frame: FrameData, to target: MTLTexture, commandBuffer cb: MTLCommandBuffer, useSemaphore: Bool = true) {
        if useSemaphore {
            frameSemaphore.wait()
            cb.addCompletedHandler { [weak self] _ in self?.frameSemaphore.signal() }
        }

        let buf = buffers[bufferIdx]
        bufferIdx = (bufferIdx + 1) % buffers.count
        let ptr = buf.contents().bindMemory(to: SpriteInstance.self, capacity: maxInstances)
        var cursor = 0

        func encode(_ enc: MTLRenderCommandEncoder, items: [SpriteInstance], xform: SIMD4<Float>, viewport: MTLViewport, sampler: MTLSamplerState) {
            guard !items.isEmpty else { return }
            let count = min(items.count, maxInstances - cursor)
            guard count > 0 else { return }
            items.withUnsafeBufferPointer { src in
                ptr.advanced(by: cursor).update(from: src.baseAddress!, count: count)
            }
            var xf = xform
            enc.setViewport(viewport)
            enc.setRenderPipelineState(spritePSO)
            enc.setVertexBuffer(buf, offset: cursor * MemoryLayout<SpriteInstance>.stride, index: 0)
            enc.setVertexBytes(&xf, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
            enc.setFragmentTexture(atlas.texture, index: 0)
            enc.setFragmentSamplerState(sampler, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: count)
            cursor += count
        }

        let fullVP = MTLViewport(originX: 0, originY: 0, width: Double(target.width), height: Double(target.height), znear: 0, zfar: 1)
        let picVP = MTLViewport(
            originX: Double(frame.picturePx.x),
            originY: Double(frame.picturePx.y),
            width: Double(max(1, frame.picturePx.z)),
            height: Double(max(1, frame.picturePx.w)),
            znear: 0, zfar: 1
        )

        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = target
        rp.colorAttachments[0].loadAction = .clear
        rp.colorAttachments[0].storeAction = .store
        rp.colorAttachments[0].clearColor = frame.clearColor
        if let enc = cb.makeRenderCommandEncoder(descriptor: rp) {
            encode(enc, items: frame.world, xform: frame.worldXform, viewport: picVP, sampler: nearestSampler)
            encode(enc, items: frame.hud, xform: frame.hudXform, viewport: picVP, sampler: linearSampler)
            encode(enc, items: frame.hudSprites, xform: frame.hudXform, viewport: picVP, sampler: nearestSampler)
            encode(enc, items: frame.overlay, xform: frame.overlayXform, viewport: fullVP, sampler: linearSampler)
            enc.endEncoding()
        }
    }
}
