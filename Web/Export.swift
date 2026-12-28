import Foundation
import Metal

// This game's atlas is made on the graphics card; the exporter wants it under the names the other games use.
extension Atlas {
    static func build() -> Atlas { Atlas(device: MTLCreateSystemDefaultDevice()!)! }
    var pixels: [UInt8] { buf }
    var rects: [String: AtlasRect] { entries }
}
extension AtlasRect { var pixelSize: CGSize { px.size } }
extension FontStyle { var rawValue: Int { Self.allCases.firstIndex(of: self)! } }
