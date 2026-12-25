import CoreGraphics
import Foundation

/// Draws the cherry tree in the cats' pixels. The same age and bloom always give the same picture.
struct TreeArt {
    static let width = 68, height = 64
    static let middle = 34
    /// The pot's rows, with the soil on top, and half its width.
    static let pot = 9, potHalf = 12

    private typealias Point = (x: Double, y: Double)
    private struct Limb {
        var a: Point, b: Point
        var from: Double, to: Double
        /// The size of tree that first has it.
        var born = 0.0
    }
    /// A cloud of blossoms.
    private struct Puff { var c: Point, r: Double, born: Double }

    private static let limbs: [Limb] = [
        Limb(a: (0, 0), b: (-2.5, 7), from: 6.5, to: 5), Limb(a: (-2.5, 7), b: (0.5, 14), from: 5, to: 4.6),
        Limb(a: (0.5, 14), b: (3, 20), from: 4.6, to: 3.8), Limb(a: (3, 20), b: (1, 27), from: 3.8, to: 3),
        Limb(a: (1, 27), b: (-2, 33), from: 3, to: 2), Limb(a: (-2, 33), b: (-1, 38), from: 2, to: 1),
        Limb(a: (0.5, 14), b: (-7, 18), from: 3, to: 2.2, born: 0.55), Limb(a: (-7, 18), b: (-15, 19), from: 2.2, to: 1.2, born: 0.55),
        Limb(a: (-7, 18), b: (-11, 24), from: 1.6, to: 1, born: 0.75), Limb(a: (3, 20), b: (10, 23), from: 2.8, to: 2, born: 0.45),
        Limb(a: (10, 23), b: (18, 23), from: 2, to: 1.1, born: 0.45), Limb(a: (10, 23), b: (14, 29), from: 1.6, to: 1, born: 0.75),
        Limb(a: (1, 27), b: (-7, 31), from: 2, to: 1.1, born: 0.35), Limb(a: (1, 27), b: (8, 33), from: 2, to: 1.1, born: 0.35),
    ]
    private static let puffs: [Puff] = [
        Puff(c: (-16, 20), r: 6.2, born: 0.55), Puff(c: (-10, 25.5), r: 5.6, born: 0.75), Puff(c: (19, 24), r: 6.4, born: 0.45),
        Puff(c: (13, 29.5), r: 5.8, born: 0.75), Puff(c: (-9, 33), r: 6.6, born: 0.35), Puff(c: (9.5, 35), r: 6.8, born: 0.35),
        Puff(c: (-1, 40), r: 7.4, born: 0), Puff(c: (1, 33.5), r: 5.2, born: 0.6),
    ]
    /// Dark to light.
    static let pinks: [UInt32] = [0xc2557c, 0xde7f9e, 0xf0a3b9, 0xfac9d6, 0xffe9ee]
    private static let bark: [UInt32] = [0x3e2723, 0x5a3a31, 0x7a5344]

    private var pixels = [UInt32?](repeating: nil, count: width * height)

    private mutating func set(_ x: Int, _ y: Int, _ color: UInt32) {
        guard 0..<Self.width ~= x, 0..<Self.height ~= y else { return }
        pixels[y * Self.width + x] = color
    }

    // MARK: Pictures

    /// The pot by itself, so that it can be picked up while clicks go through the tree.
    static let potImage: CGImage? = {
        var art = TreeArt()
        for y in 0..<pot {
            let half = y < 1 ? 7 : y < pot - 2 ? 8 + y / 3 : potHalf
            for x in -half...half where y > 0 || abs(x) >= 4 {
                art.set(middle + x, y, x == half || y == pot - 3 ? 0x7d1226 : x < -half + 3 ? 0xdd4a62 : 0xc41e3a)
            }
        }
        for x in -10...10 { art.set(middle + x, pot, abs(x) < 9 && noise(x, 3) < 0.5 ? 0x6b8e4e : 0x4a3328) }
        return art.image(x: middle - potHalf, width: potHalf * 2 + 1, height: pot + 1)
    }()

    static func tree(size: Double, bloom: Double) -> CGImage? {
        var art = TreeArt()
        art.draw(size: size, bloom: bloom)
        return art.image(x: 0, width: width, height: height)
    }

    private func image(x: Int, width: Int, height: Int) -> CGImage? {
        guard let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        for row in 0..<height {
            for column in 0..<width {
                guard let v = pixels[row * Self.width + x + column] else { continue }
                c.setFillColor(Self.color(v))
                c.fill(CGRect(x: column, y: row, width: 1, height: 1))
            }
        }
        return c.makeImage()
    }

    static func color(_ v: UInt32) -> CGColor {
        CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }

    // MARK: Drawing

    private mutating func draw(size: Double, bloom: Double) {
        let ground = Self.pot
        if size < 0.1 {
            for (x, y) in [(-1, 1), (0, 1), (1, 1), (0, 2)] { set(Self.middle + x, ground + y, 0x5d4033) }
            set(Self.middle, ground + 3, 0x8bc34a)
            return
        }
        if size < 0.2 {
            for y in 1...7 { set(Self.middle + (y > 4 ? 1 : 0), ground + y, y < 3 ? 0x7a5344 : 0x6fa045) }
            for (x, y) in [(-3, 6), (-2, 5), (4, 8), (3, 7)] { set(Self.middle + x, ground + y, 0x6fa045) }
            for (x, y) in [(-1, 5), (-2, 6), (2, 7), (3, 8)] { set(Self.middle + x, ground + y, 0x8cc152) }
            for (x, y) in [(1, 8), (1, 9)] { set(Self.middle + x, ground + y, 0xa5d66b) }
            return
        }
        func at(_ p: Point) -> Point { (Double(Self.middle) + p.x * size, Double(ground) + p.y * size) }
        let thickness = pow(size, 0.8)
        for l in Self.limbs where l.born <= size { limb(at(l.a), at(l.b), l.from * thickness, l.to * thickness) }

        let grown = Self.puffs.filter { $0.born <= size }
        var buds: [(Int, Int)] = []
        for (i, p) in grown.enumerated() {
            let c = at(p.c), foot = at((p.c.x * 0.86, p.c.y - p.r * 0.55))
            var random = Random(seed: UInt64(i * 977 + 31))
            _ = random.next()
            for k in 0..<3 {
                let angle = Double.pi * (0.16 + 0.34 * Double(k)) + (random.next() - 0.5) * 0.3, length = p.r * size * (0.75 + random.next() * 0.4)
                let tip = (x: c.x + cos(angle) * length, y: c.y + sin(angle) * length * 0.85)
                twig(foot, tip)
                buds.append((Int(tip.x.rounded()), Int(tip.y.rounded())))
                buds.append((Int((foot.x + (tip.x - foot.x) * 0.6).rounded()), Int((foot.y + (tip.y - foot.y) * 0.6).rounded()) + 1))
            }
        }
        if bloom <= 0 { return }
        if bloom < 0.3 {
            for (i, b) in buds.enumerated() where Self.noise(i, 5) < 0.9 {
                set(b.0, b.1, Self.pinks[1])
                if Self.noise(i, 6) < 0.4 { set(b.0, b.1 + 1, Self.pinks[0]) }
            }
            return
        }
        // Opens a little more with each task, and all the way only with the last one.
        let open = bloom >= 1 ? 1.08 : 0.62 + (bloom - 0.5) * 0.6, full = bloom >= 1 ? 2 : 0.62 + (bloom - 0.5) * 0.55
        for (i, p) in grown.enumerated().sorted(by: { $0.element.c.y < $1.element.c.y }) {
            blossoms(at(p.c), p.r * size * open + 0.6, full, i)
        }
    }

    private mutating func limb(_ a: Point, _ b: Point, _ from: Double, _ to: Double) {
        let steps = max(2, Int(hypot(b.x - a.x, b.y - a.y) * 4))
        for i in 0...steps {
            let t = Double(i) / Double(steps), cx = a.x + (b.x - a.x) * t, cy = a.y + (b.y - a.y) * t, r = max(0.5, (from + (to - from) * t) / 2)
            for y in Int((cy - r).rounded())...Int((cy + r).rounded()) {
                for x in Int((cx - r).rounded())...Int((cx + r).rounded()) {
                    let dx = Double(x) - cx, dy = Double(y) - cy
                    guard dx * dx + dy * dy <= r * r + 0.3 else { continue }
                    let light = -dx / r + (Self.noise(x, y / 2, 1) - 0.5) * 0.9
                    set(x, y, r < 0.8 ? Self.bark[1] : light > 0.35 ? Self.bark[2] : light < -0.35 ? Self.bark[0] : Self.bark[1])
                }
            }
        }
    }

    /// One pixel wide.
    private mutating func twig(_ a: Point, _ b: Point) {
        let steps = max(1, Int(max(abs(b.x - a.x), abs(b.y - a.y)).rounded()))
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            set(Int((a.x + (b.x - a.x) * t).rounded()), Int((a.y + (b.y - a.y) * t).rounded()), Self.bark[1])
        }
    }

    private mutating func blossoms(_ c: Point, _ r: Double, _ full: Double, _ i: Int) {
        for y in Int(c.y - r - 2)...Int(c.y + r + 2) {
            for x in Int(c.x - r * 1.25 - 2)...Int(c.x + r * 1.25 + 2) {
                let dx = (Double(x) - c.x) / 1.2, dy = Double(y) - c.y, angle = atan2(dy, dx)
                let edge = r * (1 + 0.13 * sin(angle * 5 + Double(i) * 1.7) + 0.08 * sin(angle * 9 + Double(i)))
                guard hypot(dx, dy) <= edge, Self.noise(x / 2, y / 2, i) < full else { continue }
                let light = (dy * 0.85 - dx * 0.45) / r + (Self.noise(x / 2, (y + x / 3) / 2, i + 20) - 0.5) * 0.9
                set(x, y, Self.pinks[light < -0.62 ? 0 : light < -0.15 ? 1 : light < 0.35 ? 2 : light < 0.8 ? 3 : 4])
            }
        }
    }

    // MARK: The same chance every time

    private struct Random {
        private var s: UInt64
        init(seed: UInt64) { s = seed | 1 }
        mutating func next() -> Double {
            s ^= s << 13; s ^= s >> 7; s ^= s << 17
            return Double(s % 100_000) / 100_000
        }
    }

    private static func noise(_ x: Int, _ y: Int, _ k: Int = 0) -> Double {
        var r = Random(seed: UInt64(bitPattern: Int64(x &* 73_856_093 ^ y &* 19_349_663 ^ (k &+ 7) &* 83_492_791)))
        _ = r.next(); _ = r.next()
        return r.next()
    }
}
