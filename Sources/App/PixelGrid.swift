import CoreGraphics
import Foundation

/// The sheet a plant is drawn on, in the cats' pixels. Row 0 is the ground.
final class PixelGrid {
    static let width = 136, height = 88
    /// The column in the middle of the pot.
    static let middle = 68

    private(set) var pixels = [UInt32?](repeating: nil, count: width * height)
    private var glowing = Set<Int>()
    /// The row of the soil, and half the pot's width: the part that can be picked up.
    var soil = 0, half = 0
    /// Everything drawn from now on goes this many rows higher.
    var lift = 0

    func set(_ x: Int, _ row: Int, _ color: UInt32) {
        let y = row + lift
        guard 0..<Self.width ~= x, 0..<Self.height ~= y else { return }
        pixels[y * Self.width + x] = color
    }

    func dot(_ x: Double, _ y: Double, _ color: UInt32) { set(Int(x.rounded()), Int(y.rounded()), color) }

    /// A pixel with a soft light around it.
    func shine(_ x: Int, _ y: Int, _ color: UInt32) {
        guard 0..<Self.width ~= x, 0..<Self.height ~= y else { return }
        set(x, y, color)
        glowing.insert(y * Self.width + x)
    }

    /// The columns and rows with anything in them.
    var bounds: (x: ClosedRange<Int>, y: ClosedRange<Int>) {
        let found = pixels.indices.filter { pixels[$0] != nil }
        let columns = found.map { $0 % Self.width }
        return ((columns.min() ?? 0)...(columns.max() ?? 0), (found.first ?? 0) / Self.width...(found.last ?? 0) / Self.width)
    }

    /// The colors, with the light around glowing pixels in `halo`. `behind` shows through the gaps.
    func image(halo: UInt32? = nil, behind: PixelGrid? = nil) -> CGImage? {
        let w = Self.width, h = Self.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        func put(_ i: Int, _ color: UInt32, _ alpha: Double) {
            // Rows of an image run from the top.
            let at = ((h - 1 - i / w) * w + i % w) * 4
            for (n, shift) in [16, 8, 0].enumerated() { bytes[at + n] = UInt8((Double(color >> UInt32(shift) & 255) * alpha).rounded()) }
            bytes[at + 3] = UInt8((255 * alpha).rounded())
        }
        if let halo, !glowing.isEmpty {
            let reach = 7
            var near = [Double](repeating: 99, count: w * h)
            for g in glowing {
                for dy in -reach...reach {
                    for dx in -reach...reach {
                        let x = g % w + dx, y = g / w + dy
                        if 0..<w ~= x, 0..<h ~= y { near[y * w + x] = min(near[y * w + x], hypot(Double(dx), Double(dy))) }
                    }
                }
            }
            // In steps, as smooth light would look out of place.
            for (i, d) in near.enumerated() where d < Double(reach) { put(i, halo, 0.34 * (1 - (d / 2).rounded(.down) * 2 / Double(reach))) }
        }
        for (i, color) in pixels.enumerated() { if let c = color ?? behind?.pixels[i] { put(i, c, 1) } }
        let data = CGDataProvider(data: Data(bytes) as CFData)
        return data.flatMap {
            CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil,
                    shouldInterpolate: false, intent: .defaultIntent)
        }
    }

    static func color(_ v: UInt32) -> CGColor {
        CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
}
