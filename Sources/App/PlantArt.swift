import CoreGraphics
import Foundation

/// A plant at one moment of its life, ready to be shown.
struct PlantPicture {
    /// What the cat can walk in front of. Only the pergola has it.
    var back: CGImage?
    var front: CGImage?
    /// The pot by itself, which can be picked up, and where it is in the picture, from the ground up.
    var pot: CGImage?
    var potFrame: CGRect
    /// How far it reaches to the left and right of the middle, and up.
    var sides: ClosedRange<Int>, top: Int
    var soil: Int
}

/// Draws the plants. The same moment always gives the same picture.
@MainActor
enum PlantArt {
    /// Half the length of the pergola's path, and how high the cat walks on it.
    nonisolated static let pathHalf = 58, pathRow = 5

    /// The way they come down when a day is finished, or the plant is in full bloom.
    static func petals(_ p: Plant) -> [UInt32] {
        switch p {
        case .mushroom: [0xf0c684, 0xdca052, 0xf3e7d0]
        case .rainLily: [0xf07fae, 0xffe3ee, 0xd9578c]
        case .catGrass: [0x86c25a, 0xb0dc7c, 0x5a9e42]
        case .crocus: [0x8353c4, 0xc3a4ee, 0xf6f1ff]
        case .hyacinth: [0x7390e6, 0xf08db3, 0xc3aaf0]
        case .paperwhite: [0xfbfaf2, 0xffc93c, 0xd3d6cf]
        case .marigold: [0xffc42e, 0xf7941d, 0xdc5a24]
        case .sunflower: [0xffdc4a, 0xfac42c, 0xf0a81c]
        case .chrysanthemum: [0xd9a2f2, 0xa856cf]
        case .wisteria: [0xe6dcff, 0xbfa8f4, 0x9a7ee2]
        case .cherry: Array(TreeArt.pinks.dropFirst())
        case .krishnochura: [0xd63a1a, 0xf4512a, 0xff8350]
        case .glowshroom: [0x8df58a, 0xd6ffc4]
        case .spiderLily: [0xe8304a, 0xff7d80]
        case .flytrap: [0x7db648, 0xe8506a]
        case .waterLily: [0xffd0b0, 0xfb9a86, 0xe8606a]
        case .queen: [0xf8faff, 0xe8edfa]
        }
    }

    private static var kept: [String: PlantPicture] = [:]

    /// `part` runs from 0, a seed, to 1, in full bloom. Exotic plants show their trick only then.
    static func picture(_ p: Plant, _ part: Double, night: Bool = false, shut: Bool = false) -> PlantPicture {
        let step = part >= 1 ? 100 : min(99, max(0, Int(part * 100))), dark = night && step == 100, key = "\(p.rawValue) \(step) \(dark) \(shut)"
        if let k = kept[key] { return k }
        let (back, front) = grids(p, Double(step) / 100, night: dark, shut: shut)
        let b = front.bounds, far = back?.bounds.x ?? b.x, m = PixelGrid.middle, h = PixelGrid.height
        let image = front.image(halo: p == .glowshroom ? 0x7dff8c : 0xcfdcff)
        let pot = CGRect(x: m - front.half, y: 0, width: front.half * 2 + 1, height: front.soil + 1)
        let out = PlantPicture(
            back: back?.image(), front: image, pot: front.image(halo: nil)?.cropping(to: CGRect(x: pot.minX, y: CGFloat(h) - pot.maxY, width: pot.width, height: pot.height)),
            potFrame: pot, sides: min(b.x.lowerBound, far.lowerBound) - m...max(b.x.upperBound, far.upperBound) - m, top: b.y.upperBound, soil: front.soil)
        kept[key] = out
        return out
    }

    private static var small: [String: CGImage] = [:]

    /// All of it in one picture, cut to the space the grown plant needs.
    static func thumbnail(_ p: Plant, _ part: Double) -> CGImage? {
        let key = "\(p.rawValue) \(Int(part * 100))"
        if let s = small[key] { return s }
        let (back, front) = grids(p, part, night: false, shut: false), full = picture(p, 1)
        let image = front.image(behind: back)?.cropping(
            to: CGRect(x: PixelGrid.middle + full.sides.lowerBound, y: PixelGrid.height - 1 - full.top, width: full.sides.count, height: full.top + 1))
        small[key] = image
        return image
    }

    private static func grids(_ p: Plant, _ g: Double, night: Bool, shut: Bool) -> (PixelGrid?, PixelGrid) {
        switch p {
        case .mushroom: (nil, mushroom(g))
        case .rainLily: (nil, rainLily(g))
        case .catGrass: (nil, catGrass(g))
        case .crocus: (nil, crocus(g))
        case .hyacinth: (nil, hyacinth(g))
        case .paperwhite: (nil, paperwhite(g))
        case .marigold: (nil, marigold(g))
        case .sunflower: (nil, sunflower(g))
        case .chrysanthemum: (nil, chrysanthemum(g))
        case .wisteria: pergola(g)
        case .cherry: (nil, TreeArt.grid(part: g))
        case .krishnochura: (nil, krishnochura(g))
        case .glowshroom: (nil, glowshroom(g, night))
        case .spiderLily: (nil, spiderLily(g))
        case .flytrap: (nil, flytrap(g, shut))
        case .waterLily: (nil, waterLily(g, night))
        case .queen: (nil, queen(g, night))
        }
    }
}

// MARK: Tools

private typealias C = UInt32
private typealias Grid = PixelGrid
private let mid = PixelGrid.middle
/// The same chance every time.
private func noise(_ x: Int, _ y: Int, _ k: Int = 0) -> Double {
    var s = UInt64(bitPattern: Int64(x &* 73856093 ^ y &* 19349663 ^ (k &+ 7) &* 83492791)) | 1
    for _ in 0..<3 {
        s ^= s << 13
        s ^= s >> 7
        s ^= s << 17
    }
    return Double(s % 100000) / 100000
}
/// Greens, dark to light.
private let gD: C = 0x3f7a35, gM: C = 0x5a9e42, gL: C = 0x86c25a, gX: C = 0xb0dc7c
private extension Grid {
    /// half width of the rim, height without the soil
    func pot(_ half: Int, _ h: Int) {
        soil = h
        self.half = half
        for y in 0..<h {
            let w = y >= h - 2 ? half : half - 2 - (h - 3 - y) / 3
            for x in -w...w {
                if y == 0, abs(x) < w - 2, half > 6 { continue }
                set(mid + x, y, x == w || y == h - 3 ? 0x7d1226 : x < -w + (half > 6 ? 3 : 2) ? 0xdd4a62 : 0xc41e3a)
            }
        }
        for x in -(half - 2)...(half - 2) { set(mid + x, h, noise(x, 3) < 0.3 && abs(x) < half - 3 ? 0x6b8e4e : 0x4a3328) }
    }
    func line(_ a: (Double, Double), _ b: (Double, Double), _ c: C, _ w: Int = 1) {
        let n = max(1, Int(max(abs(b.0 - a.0), abs(b.1 - a.1)).rounded()))
        for i in 0...n {
            let t = Double(i) / Double(n)
            for k in 0..<w { dot(a.0 + (b.0 - a.0) * t + Double(k), a.1 + (b.1 - a.1) * t, c) }
        }
    }
    /// a blade from the soil: bends sideways as it rises
    func blade(_ x: Double, _ h: Double, _ bend: Double, _ w: Int, _ c: C, _ edge: C) {
        guard h >= 1 else { return }
        let n = Int(h.rounded())
        for i in 1...n {
            let t = Double(i) / Double(n), X = x + bend * t * t, ww = i > n - 2 ? 1 : w
            for k in 0..<ww { dot(X + Double(k), Double(soil + i), k == 0 && w > 1 ? edge : c) }
        }
    }
    func sprite(_ rows: [String], _ p: [Character: C], _ cx: Double, _ cy: Double) {
        let h = rows.count
        for (y, r) in rows.enumerated() {
            let w = r.count
            for (x, ch) in r.enumerated() { if let c = p[ch] { set(Int(cx.rounded()) - w / 2 + x, Int(cy.rounded()) + h / 2 - y, c) } }
        }
    }
}
/// 0 until `a`, 1 from `b` on.
private func ramp(_ g: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (g - a) / (b - a))) }
/// A mound with the first green.
private func bump(_ g: Grid) {
    for (x, y) in [(-1, 1), (0, 1), (1, 1), (0, 2)] { g.set(mid + x, g.soil + y, 0x5d4033) }
    g.set(mid, g.soil + 3, 0x8bc34a)
}

private extension Grid {
    /// with a dark edge below, so that flowers in a crowd stay apart
    func flower(_ rows: [String], _ p: [Character: C], _ shade: C, _ x: Double, _ y: Double) {
        sprite(rows, p.mapValues { _ in shade }, x, y - 1)
        sprite(rows, p, x, y)
    }
    /// a pointed petal; angle 0 is up
    func petal(_ x: Double, _ y: Double, _ deg: Double, _ len: Double, _ wide: Double, _ c: [C], _ squash: Double = 1, _ lit: Bool = false) {
        let a = deg * .pi / 180
        let R = Int(len + 2)
        for j in -R...R {
            for i in -R...R {
                let px = Double(i), py = Double(j) / squash, u = (px * sin(a) + py * cos(a)) / len, v = px * cos(a) - py * sin(a)
                guard u >= 0, u <= 1 else { continue }
                let hw = wide * pow(sin(.pi * pow(u, 0.8) * 0.93 + 0.12), 0.75)
                guard abs(v) <= hw + 0.15 else { continue }
                let k = abs(v) > hw - 0.75 && wide > 1.2 ? c[3] : u < 0.35 ? c[0] : u < 0.72 ? c[1] : c[2]
                let X = Int((x + px).rounded()), Y = Int((y + Double(j)).rounded())
                lit ? shine(X, Y, k) : set(X, Y, k)
            }
        }
    }
}
// MARK: Plants. `g` runs from 0 to 1.

private func mushroom(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(11, 6)
    let s = a.soil
    func one(_ x: Int, _ h: Int, _ w: Int) {
        for y in 1...max(1, h) {
            a.set(mid + x, s + y, 0xf3e7d0)
            a.set(mid + x + 1, s + y, 0xcdb995)
        }
        let rows = w >= 6 ? [0, 0, 1, 1, 2, 3] : w >= 4 ? [0, 0, 1, 2] : w == 3 ? [0, 0, 1] : [0]
        for (i, cut) in rows.enumerated() {
            let y = s + h + i, half = w / 2 + 1 - cut
            guard half >= 0 else { continue }
            for d in (-half)...(half + 1) {
                a.set(
                    mid + x + d, y,
                    i == 0 ? ((d + 20) % 2 == 0 ? 0x6e421c : 0xa8692f) : i == rows.count - 1 ? 0xf0c684 : d < -half / 3 ? 0xdca052 : d == half + 1 ? 0x9a5d2a : 0xbf7d3a)
            }
        }
    }
    let all: [(Int, Int, Int, Double)] = [
        (-7, 8, 5, 0.1), (5, 10, 6, 0), (-2, 13, 6, 0), (9, 5, 4, 0.3), (-10, 4, 3, 0.4), (-4, 4, 4, 0.2), (2, 5, 5, 0.15), (6, 2, 3, 0.5), (-7, 1, 2, 0.6),
        (-1, 1, 2, 0.5),
    ]
    for f in all where g >= f.3 {
        let k = ramp(g, f.3 - 0.25, 1)
        one(f.0, max(1, Int((Double(f.1) * k).rounded())), g < 0.12 ? 1 : k > 0.75 ? f.2 : k > 0.45 ? min(4, f.2) : 2)
    }
    return a
}

private let lily = ["....P....", ".PP.P.PP.", ".PpPPPpP.", "..PpWpP..", ".PPWYWPP.", "PPPpWpPPP", "..PPPPP..", ".PP.P.PP."]
private let lilyHalf = ["P..P..P", "PP.P.PP", ".PpPpP.", ".PPpPP.", "..PPP..", "...g..."]

private func rainLily(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(14, 6)
    if g < 0.1 {
        for x in [-7.0, 0, 7] { a.sprite([".g.", "DCC", "DCC"], ["g": 0xa5d66b, "C": 0xc9a27a, "D": 0x9c7550], Double(mid) + x, Double(a.soil + 2)) }
        return a
    }
    let k = ramp(g, 0, 0.6), s = Double(a.soil)
    for i in 0..<26 {
        let x = Double(i % 13) * 1.9 - 11.5, n = noise(i, 3)
        a.blade(Double(mid) + x, (6 + n * 6) * k, (x * 0.35 + (noise(i, 4) - 0.5) * 5) * k, 1, [gM, gD, gL][i % 3], gD)
    }
    let pal: [Character: C] = ["P": 0xf07fae, "p": 0xd9578c, "W": 0xffe3ee, "Y": 0xffd24a, "g": gM]
    for (x, y, b) in [(-9.5, 13.0, 0.05), (9.5, 14.0, 0.12), (0, 18, 0), (-15, 7, 0.2), (15, 8, 0.25), (-5, 8, 0.1), (5.5, 8, 0.16)] {
        let u = ramp(g, 0.3 + b, 0.95)
        guard u > 0 else { continue }
        let X = Double(mid) + x * (0.6 + 0.4 * u), Y = s + y * u + 2
        a.line((Double(mid) + x * 0.6, s + 1), (X, Y), gL)
        if u >= 1 {
            a.flower(lily, pal, 0xa83a6c, X, Y + 2)
        } else if u > 0.55 {
            a.sprite(lilyHalf, pal, X, Y + 2)
        } else {
            a.sprite([".P.", "PPp", "PPp", ".g."], pal, X, Y + 1)
        }
    }
    return a
}

private func catGrass(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(13, 6)
    if g < 0.1 {
        for x in stride(from: -10, through: 10, by: 3) { a.set(mid + x, a.soil + 1, 0xe2c078) }
        return a
    }
    for i in 0..<60 {
        let x = Double(i % 20) * 1.2 - 11.4, n = noise(i, 1), h = (9 + n * 9 - abs(x) * 0.3) * g + 1, b = (x * 0.5 + (noise(i, 2) - 0.5) * 5) * g
        a.blade(Double(mid) + x, h, b, 1, [gD, gM, gL][(i * 7 + i / 20) % 3], gD)
        if g > 0.6 { a.dot(Double(mid) + x + b, Double(a.soil) + Double(Int(h.rounded())), gX) }
    }
    return a
}

private let crocusFull = ["..P.P..", "P.PpP.P", "PPPoPPP", "PpPOPpP", "PpPOPpP", ".PpPpP.", "..PpP..", "...w...", "...w..."]
private let crocusBud = [".P.", "PPp", "PPp", "PPp", ".P.", ".w.", ".w."]

private func crocus(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(15, 6)
    let s = Double(a.soil)
    if g < 0.1 {
        for x in [-9.0, -3, 3, 9] { a.sprite([".g.", "DCC", "DCC"], ["g": 0xa5d66b, "C": 0xd2a679, "D": 0xa67c52], Double(mid) + x, s + 2) }
        return a
    }
    let k = ramp(g, 0, 0.7)
    for i in 0..<30 {
        let x = Double(i % 15) * 1.8 - 12.6
        a.blade(Double(mid) + x, (6 + noise(i, 6) * 6) * k, (x * 0.25 + (noise(i, 7) - 0.5) * 4) * k, 1, [gM, gD, gL][i % 3], gD)
    }
    let deep: [Character: C] = ["P": 0x8353c4, "p": 0x6438a0, "o": 0xffc04a, "O": 0xf08a24, "w": 0xe6dcf2],
        pale: [Character: C] = ["P": 0xc3a4ee, "p": 0x9b78d2, "o": 0xffc04a, "O": 0xf08a24, "w": 0xf2ecfa],
        white: [Character: C] = ["P": 0xf6f1ff, "p": 0xb9a2dc, "o": 0xffc04a, "O": 0xf08a24, "w": 0xe6dcf2]
    for (x, y, b, c) in [
        (-12.0, 8.0, 0.1, 0), (-4, 11, 0, 1), (4.5, 10, 0.06, 0), (12.5, 8, 0.14, 2), (-16.5, 3, 0.2, 1), (-8, 4, 0.12, 2), (0, 4, 0.04, 0), (8.5, 3, 0.16, 1),
        (16.5, 3, 0.22, 0),
    ] as [(Double, Double, Double, Int)] {
        let u = ramp(g, 0.3 + b, 0.95)
        guard u > 0 else { continue }
        a.flower(u >= 1 ? crocusFull : crocusBud, [deep, pale, white][c], 0x4a2880, Double(mid) + x * (0.75 + 0.25 * u), s + y * u + 5)
    }
    return a
}

private func hyacinth(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(16, 7)
    let s = Double(a.soil)
    let sets: [(Double, Double, [C], Double)] = [
        (-11, 17, [0xb03a6c, 0xd9608f, 0xf08db3, 0xffc6da], 0.06), (11, 18, [0x7a5cb0, 0x9f82d6, 0xc3aaf0, 0xe8dcff], 0.1),
        (0, 24, [0x34489c, 0x4c66c9, 0x7390e6, 0xaac0f8], 0),
    ]
    for q in sets {
        let X = Double(mid) + q.0
        if g < 0.1 {
            a.sprite([".g.", "DCC", "DCC"], ["g": 0xa5d66b, "C": 0x9a5a86, "D": 0x74406a], X, s + 2)
            continue
        }
        let k = ramp(g, q.3, 0.65 + q.3), stem = ramp(g, 0.25 + q.3, 1)
        for (x, h, b) in [(-3.0, 13.0, -4.0), (3, 13, 4)] { a.blade(X + x - 1, h * k, b * k, 3, gM, gD) }
        if stem > 0 {
            let top = q.1 * stem, len = (q.1 - 6) * ramp(g, 0.25 + q.3, 0.95), open = ramp(g, 0.55 + q.3, 1)
            a.line((X, s + 1), (X, s + top - 2), gL, 2)
            let y0 = Int(top - len), cx = Int(X)
            for y in y0...max(y0, Int(top)) {
                let t = Double(y - y0) / max(1, len), w = (1.8 + 3.4 * open) * (t > 0.75 ? 1 - (t - 0.75) * 2.6 : t < 0.12 ? 0.75 : 1)
                for x in Int(-w - 1)...Int(w + 1) where abs(Double(x)) <= w + (noise(x / 2, y / 2, 4) - 0.4) * 1.4 * open {
                    let m = (x + 40 + (y % 4 < 2 ? 0 : 2)) % 4, r = y % 2, side = Double(x) / max(1, w)
                    let v = m == 0 && r == 0 ? 0 : m == 2 && r == 1 ? 3 : side < -0.2 ? 2 : side > 0.55 ? 0 : (m + r) % 2 == 0 ? 2 : 1
                    a.set(cx + x, a.soil + y, open < 0.3 ? [gD, gM, gL, q.2[3]][v] : q.2[v])
                }
            }
        }
        a.blade(X - 4, 7 * k, -2.5 * k, 3, gL, gM)
        a.blade(X + 2, 7 * k, 2.5 * k, 3, gL, gM)
    }
    return a
}

private let narc = [".W.W.", "WWWWW", ".WYW.", "WWYWs", ".W.s."]

private func paperwhite(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(16, 7)
    let s = Double(a.soil)
    if g < 0.1 {
        for x in [-10.0, -3, 4, 11] { a.sprite([".g.", "DCC", "DCC"], ["g": 0xa5d66b, "C": 0xb98a5e, "D": 0x8a6240], Double(mid) + x, s + 2) }
        return a
    }
    let k = ramp(g, 0, 0.7)
    for i in 0..<30 {
        let x = Double(i % 15) * 1.9 - 13.3
        a.blade(Double(mid) + x, (13 + noise(i, 6) * 9) * k, (x * 0.28 + (noise(i, 7) - 0.5) * 4) * k, i % 3 == 0 ? 2 : 1, [gM, gD, gL][i % 3], gD)
    }
    let pal: [Character: C] = ["W": 0xfbfaf2, "s": 0xd3d6cf, "Y": 0xffc93c, "g": gL]
    for (x, y, b) in [(-11.0, 25.0, 0.05), (11, 26, 0.08), (0, 30, 0), (-17, 17, 0.14), (17, 18, 0.16), (-6, 19, 0.04), (6, 20, 0.1)] {
        let u = ramp(g, 0.35 + b, 0.95)
        guard u > 0 else { continue }
        let X = Double(mid) + x * (0.6 + 0.4 * u), Y = s + y * u
        a.line((Double(mid) + x * 0.6, s + 1), (X, Y), gL)
        if u < 0.7 {
            a.sprite([".W.", "gWs", "gWs", ".g."], pal, X, Y + 1)
        } else {
            for q in u < 1 ? [(0.0, 2.0)] : [(0, 4), (-3.5, 0), (3.5, 0)] { a.flower(narc, pal, 0x9aa694, X + q.0, Y + q.1) }
        }
    }
    return a
}

private func pom(_ a: Grid, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: [C], _ seed: Int) {
    for y in Int(-ry - 1)...Int(ry + 1) {
        for x in Int(-rx - 1)...Int(rx + 1) {
            let d = hypot(Double(x) / rx, Double(y) / ry)
            guard d <= 1.08 else { continue }
            let light = Double(y) / ry * 0.7 - Double(x) / rx * 0.4, ring = Int(d * 3.2 + 0.3) % 2,
                v = light + (ring == 0 ? 0.25 : -0.3) + (noise(x, y, seed) - 0.5) * 0.5
            a.dot(cx + Double(x), cy + Double(y), v > 0.55 ? c[3] : v > 0.05 ? c[2] : v > -0.5 ? c[1] : c[0])
        }
    }
}
private func leafy(_ a: Grid, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ seed: Int, _ fill: Double = 0.9) {
    for y in Int(-ry - 1)...Int(ry + 1) {
        for x in Int(-rx - 1)...Int(rx + 1) {
            let d = hypot(Double(x) / rx, Double(y) / ry)
            guard d <= 1 + (noise(x / 2, y / 2, seed) - 0.5) * 0.5, noise(x, y, seed + 3) < fill else { continue }
            let v = Double(y) / ry * 0.6 - Double(x) / rx * 0.35 + (noise(x / 2, y, seed + 1) - 0.5) * 1.2
            let Y = cy + Double(y)
            if Y > Double(a.soil) { a.dot(cx + Double(x), Y, v > 0.5 ? gL : v > -0.25 ? gM : gD) }
        }
    }
}

private func marigold(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(15, 7)
    if g < 0.1 {
        for x in [-8.0, 0, 8] {
            for (i, j) in [(-1, 1), (0, 1), (1, 1), (0, 2)] { a.set(mid + Int(x) + i, a.soil + j, 0x5d4033) }
            a.set(mid + Int(x), a.soil + 3, 0x8bc34a)
        }
        return a
    }
    let s = Double(a.soil), k = ramp(g, 0, 0.8)
    if g < 0.4 {
        for q in [-9.0, 0, 9] {
            a.line((Double(mid) + q, s + 1), (Double(mid) + q, s + min(7, 2 + g * 18)), gD, 1)
            for (x, y) in [(-2.0, 3.0), (2, 4), (-1, 6), (1, 8)] where y < 2 + g * 18 { leafy(a, Double(mid) + q + x, s + y, 2.6, 1.5, Int(y + q)) }
        }
        return a
    }
    leafy(a, Double(mid), s + 1 + 7 * k, 20 * k, 9 * k, 3, 0.96)
    let gold: [C] = [0xc98508, 0xeca516, 0xffc42e, 0xffe27a], fire: [C] = [0xb5430f, 0xe06a12, 0xf7941d, 0xffc247], rust: [C] = [0x7e1f12, 0xb8351a, 0xdc5a24, 0xf6a04a]
    for (i, q) in [
        (-15.0, 10.0, 0.7), (15, 11, 0.75), (-6.5, 17, 0.6), (6.5, 17.5, 0.65), (0, 12, 0.7), (-10.5, 4.5, 0.85), (10.5, 5, 0.85), (-1, 5, 0.9), (-15, 16, 0.9),
        (14.5, 17, 0.92), (5, 11, 0.95),
    ].enumerated() {
        let X = Double(mid) + q.0 * k, Y = s + q.1 * k + 1
        if g >= 0.95 || (g >= q.2 && i < 4) {
            pom(a, X, Y - 0.6, 4.3, 3.5, [0x7a2c0a, 0x7a2c0a, 0x7a2c0a, 0x7a2c0a], i)
            pom(a, X, Y + 1, 4.2, 3.3, [fire, gold, rust][i % 3], i)
        } else if g >= 0.6 {
            a.sprite([".O.", "OoO", ".g."], ["O": 0xf7941d, "o": 0xe06a12, "g": gM], X, Y + 1)
        }
    }
    return a
}

private func sunflower(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(16, 8)
    let s = Double(a.soil)
    for (x0, tall, size, late) in [(-13.0, 21.0, 0.86, 0.08), (13, 25, 0.9, 0.05), (0, 38, 1.08, 0)] {
        let X = Double(mid) + x0
        if g < 0.1 {
            for (i, j) in [(-1, 1), (0, 1), (1, 1), (0, 2)] { a.set(Int(X) + i, a.soil + j, 0x5d4033) }
            a.set(Int(X), a.soil + 3, 0x8bc34a)
            continue
        }
        let G = max(0.1, g - late * (1 - g) * 4), k = ramp(G, 0, 0.95), h = 4 + (tall - 4) * k
        a.line((X, s + 1), (X, s + h), gM, 2)
        for y in 1...Int(h) { a.set(Int(X) + 1, a.soil + y, gD) }
        func leaf(_ y: Double, _ dir: Double, _ l: Double) {
            let n = Int(l)
            guard n > 1 else { return }
            for i in 0...n {
                let t = Double(i) / l, w = sin(min(1, t * 1.05) * .pi) * l * 0.3 + 0.5, cy = s + y + sin(t * 2.2) * l * 0.28
                for j in Int(-w)...Int(w) { a.dot(X + (dir > 0 ? 1 : 0) + dir * Double(i + 1), cy + Double(j), j == 0 ? gD : j > 0 ? gL : gM) }
            }
        }
        for (i, y) in [4.0, 10, 16, 22].enumerated() where y < h - 7 * size {
            let sz = min(8.5 - Double(i) * 0.8, (h - y) * 0.5) * size
            leaf(y, i % 2 == 0 ? -1 : 1, sz)
            leaf(y + 2, i % 2 == 0 ? 1 : -1, sz * 0.85)
        }
        let cx = X + 0.5, cy = s + h + 2
        if G < 0.45 {
            a.sprite(["L.L", "LML", ".M."], ["L": gL, "M": gM], X, s + h + 1)
        } else if g < 0.92 {
            let r = (3 + ramp(G, 0.45, 0.9) * 2) * size
            for y in -6...6 {
                for x in -6...6 {
                    let d = hypot(Double(x), Double(y))
                    if d <= r + 0.4 { a.dot(cx + Double(x), cy + Double(y), d > r - 1 ? (noise(x, y, 2) < 0.5 ? gL : gM) : y > 0 ? 0xf2b51d : gM) }
                }
            }
        } else {
            for y in -13...13 {
                for x in -13...13 {
                    let d = hypot(Double(x), Double(y)) / size, an = atan2(Double(y), Double(x)), p = abs(sin(an * 7)), edge = 6.6 + 3.8 * pow(p, 0.6)
                    guard d <= edge else { continue }
                    if d < 5.2 {
                        let q = (x + y + 40) % 2 == 0
                        a.dot(cx + Double(x), cy + Double(y), d < 2.4 ? (q ? 0x6b4a1e : 0x4a3012) : d > 4.2 ? 0x8a5a20 : (q ? 0x5c3b16 : 0x3e270e))
                    } else {
                        a.dot(cx + Double(x), cy + Double(y), p < 0.35 ? 0xd98a12 : Double(y) - Double(x) > 2 ? 0xffdc4a : d < 6.5 ? 0xf0a81c : 0xfac42c)
                    }
                }
            }
        }
    }
    return a
}

private let mum = ["..TTT..", ".TRTRT.", "TRTYTRT", "TTYYYTT", "TRTYTRT", ".TRrRT.", "..rrr.."]
private let mumS = [".TTT.", "TRYRT", "TYYYT", "rRTRr", ".rrr."]
private func chrysanthemum(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(13, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), k = ramp(g, 0, 0.9)
    a.line((Double(mid), s + 1), (Double(mid), s + 4 + 9 * k), 0x6d5230, 2)
    if g < 0.4 {
        let u = 0.5 + g * 1.4
        for (x, y) in [(-3.0, 3.0), (3, 4), (-3, 7), (4, 8), (0, 11)] { leafy(a, Double(mid) + x * u, s + y * u, 3 * u, 1.8 * u, Int(y)) }
        return a
    }
    let R = 24 * k, base = s + 7 * k
    for x in Int(-R)...Int(R) {
        let top = sqrt(max(0, 1 - pow(Double(x) / R, 2))) * R * 1.05
        for y in 0...Int(top) {
            let v = noise(x / 2, y / 2, 5) + Double(y) / R * 0.5 - Double(x) / R * 0.2
            a.dot(Double(mid) + Double(x), base + Double(y), v > 1.0 ? gL : v > 0.45 ? gM : gD)
        }
    }
    for x in [-9.0, -4, 5, 10] { a.line((Double(mid), s + 4), (Double(mid) + x * k, base), 0x6d5230) }
    let pal: [Character: C] = ["T": 0xd9a2f2, "R": 0xa856cf, "r": 0x6b2c92, "Y": 0xffe08a]
    // Flowers over the dome, from the back row at the top to the front.
    var spots: [(Double, Double)] = []
    for (ring, n) in [(3, 5), (2, 6), (1, 7), (0, 8)] {
        let y = (Double(ring) * 6 + 2.5) * k, w = sqrt(max(0, 1 - pow(y / (R * 1.12), 2))) * R - 1
        for i in 0..<n {
            let t = (Double(i) + 0.5) / Double(n) * 2 - 1, x = t * w * 1.02
            spots.append((x + (noise(i, ring, 8) - 0.5) * 1.6, y + (1 - t * t) * 3.2 + (noise(i, ring, 9) - 0.5) * 1.6))
        }
    }
    for (i, q) in spots.enumerated() {
        let X = Double(mid) + q.0, Y = base + q.1
        if g >= 0.95 {
            a.sprite(noise(i, 4) < 0.3 ? mumS : mum, pal, X, Y)
        } else if g >= 0.6 {
            if i % 2 == 0 { a.sprite([".T.", "TRT", ".r."], pal, X, Y) } else { a.sprite(["g", "T"], ["g": gX, "T": 0xa856cf], X, Y) }
        }
    }
    return a
}
private extension Grid {
    func limb(_ a: (Double, Double), _ b: (Double, Double), _ w0: Double, _ w1: Double, _ c: [C]) {
        let n = max(2, Int(hypot(b.0 - a.0, b.1 - a.1) * 3))
        for i in 0...n {
            let t = Double(i) / Double(n), cx = a.0 + (b.0 - a.0) * t, cy = a.1 + (b.1 - a.1) * t, r = max(0.5, (w0 + (w1 - w0) * t) / 2)
            for y in Int((cy - r).rounded())...Int((cy + r).rounded()) {
                for x in Int((cx - r).rounded())...Int((cx + r).rounded()) {
                    let dx = Double(x) - cx, dy = Double(y) - cy
                    if dx * dx + dy * dy <= r * r + 0.3 {
                        let l = -dx / r + (noise(x, y / 2, 1) - 0.5) * 0.9
                        set(x, y, r < 0.8 ? c[1] : l > 0.35 ? c[2] : l < -0.35 ? c[0] : c[1])
                    }
                }
            }
        }
    }
}
private func sapling(_ a: Grid, _ k: Double, _ leaf: [C]) {
    let s = Double(a.soil)
    a.line((Double(mid), s + 1), (Double(mid) + 1, s + 13 * k), 0x7a5344)
    for (i, y) in [4.0, 7, 10, 13].enumerated() {
        let d = i % 2 == 0 ? -1.0 : 1
        for q in 1...5 {
            a.dot(Double(mid) + d * Double(q), s + y * k + Double(q) * 0.5, leaf[1])
            a.dot(Double(mid) + d * Double(q), s + y * k + Double(q) * 0.5 + 1, leaf[2])
        }
    }
}
private func krishnochura(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(15, 9)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), m = Double(mid)
    if g < 0.2 {
        sapling(a, 0.5 + g * 3, [0x2f6b2c, 0x4d9440, 0x82bf58])
        return a
    }
    let k = 0.25 + 0.75 * g, bark: [C] = [0x3f322b, 0x5f4d41, 0x86705f], far: [C] = [0x2e2520, 0x43362f, 0x574840]
    func limb(_ p: [(Double, Double)], _ w0: Double, _ w1: Double, _ c: [C]) {
        for i in 1..<p.count {
            let u = Double(i - 1) / Double(p.count - 1), v = Double(i) / Double(p.count - 1)
            a.limb((m + p[i - 1].0 * k, s + p[i - 1].1 * k), (m + p[i].0 * k, s + p[i].1 * k), (w0 + (w1 - w0) * u) * k, (w0 + (w1 - w0) * v) * k, c)
        }
    }
    let green: [[C]] = [[0x1f4a26, 0x2b5f2f, 0x3b7638], [0x2c6a2e, 0x438a3a, 0x64a84a], [0x3a8034, 0x5aa544, 0x8fcb5e]]
    let red: [[C]] = [[0x7a1509, 0xa3210f, 0xc23417], [0xa31e0e, 0xd63a1a, 0xef5a2a], [0xc92c14, 0xf4512a, 0xff8350]]
    // drooping feathery leaves with a loose spray of flowers on top; tone 0 is far away, 2 is near
    func spray(_ x: Double, _ y: Double, _ rx0: Double, _ tone: Int, _ seed: Int) {
        let cx = m + x * k, cy = s + y * k, rx = rx0 * k, ry = rx * 0.42, G = green[tone], R = red[tone]
        for f in 0..<7 {
            let d = Double(f) / 3 - 1, L = rx * (0.95 + noise(f, seed, 1) * 0.4), drop = 0.35 + noise(f, seed, 2) * 0.35
            var i = 0.0
            while i <= L {
                let t = i / L, X = cx + d * i, Y = cy - 1 + (1 - abs(d)) * 2 - pow(t, 1.7) * L * drop
                a.dot(X, Y, G[1])
                if Int(i) % 2 == 0 {
                    a.dot(X, Y - 1, G[0])
                    a.dot(X + (d < 0 ? -1 : 1), Y + 1, G[2])
                }
                i += 1
            }
        }
        guard g >= 0.65 else {
            for j in 0...Int(ry) {
                for i in Int(-rx)...Int(rx) where hypot(Double(i) / rx, Double(j) / ry) < 1 && noise(i + 90, j, seed) < 0.6 {
                    a.dot(cx + Double(i), cy + Double(j), G[noise(i, j, seed + 1) < 0.4 ? 2 : 1])
                }
            }
            return
        }
        let fill = g >= 1 ? 0.8 : 0.3
        for j in Int(-ry * 0.6)...Int(ry + 1) {
            for i in Int(-rx)...Int(rx) {
                let e = 1 + (noise((i + 90) / 2, (j + 90) / 2, seed + 3) - 0.5) * 0.7, d = hypot(Double(i) / rx, (Double(j) - ry * 0.15) / ry)
                guard d <= e, noise((i + 91) / 2, (j + 90) / 2, seed + 5) < fill * (1.12 - d * 0.35) else { continue }
                let v = Double(j) / ry * 0.7 - Double(i) / rx * 0.2 + (noise(i, j, seed + 6) - 0.5) * 0.9
                a.dot(cx + Double(i), cy + Double(j), tone > 0 && noise(i + 7, j, seed + 8) > 0.975 ? 0xffd166 : v > 0.4 ? R[2] : v > -0.2 ? R[1] : R[0])
            }
        }
        if g >= 1 {
            for q in 0..<5 {
                let X = cx + (noise(q, seed, 11) - 0.5) * rx * 2.3, Y = cy + (noise(q, seed, 12) - 0.25) * ry * 1.9
                a.dot(X, Y, R[2])
                a.dot(X + 1, Y, R[1])
                a.dot(X, Y + 1, R[1])
            }
        }
    }
    // It leans far out to the left. No two branches end at the same height.
    // 1 far away
    limb([(8, 14), (4, 30), (-6, 40), (-14, 52), (-17, 60)], 4, 1, far)
    limb([(9, 14), (14, 28), (12, 40), (14, 50)], 3.4, 1, far)
    for (i, q) in [(-37.0, 43.0, 9.0), (-25, 50, 10), (-12, 47, 9), (-19, 61, 9), (-5, 57, 9), (2, 44, 8), (12, 51, 9), (22, 40, 7)].enumerated() {
        spray(q.0, q.1, q.2, 0, i * 7 + 3)
    }
    // 2 the middle
    limb([(7, 14), (0, 26), (-9, 36), (-11, 50), (-9, 64)], 4.8, 1.2, bark)
    limb([(-16, 26), (-26, 37), (-30, 47), (-37, 52)], 3, 1, bark)
    limb([(3, 22), (7, 35), (3, 47), (7, 54)], 2.8, 1, bark)
    for (i, q) in [(-48.0, 42.0, 7.0), (-38, 53, 9), (-27, 58, 7), (-9, 68, 9), (-19, 66, 6), (1, 62, 7), (8, 57, 8), (18, 49, 6)].enumerated() {
        spray(q.0, q.1, q.2, 1, i * 7 + 101)
    }
    // 3 up close: the leaning trunk, one long low arm and a short one
    for (x, w) in [(-6.0, 2.6), (-2, 3), (14, 2.6), (10, 3)] { a.limb((m + x * k, s), (m + 6 * k, s + 6 * k), w * k, 3 * k, bark) }
    limb([(6, 0), (5, 6), (9, 12), (6, 18)], 8, 5.6, bark)
    limb([(7, 15), (-2, 21), (-14, 24), (-26, 29), (-37, 29), (-51, 25)], 5.4, 1.1, bark)
    limb([(8, 15), (16, 21), (21, 29), (29, 33)], 4, 1.1, bark)
    limb([(-14, 24), (-20, 33), (-19, 42)], 2.4, 1, bark)
    limb([(-37, 29), (-42, 35), (-44, 37)], 1.8, 1, bark)
    for (i, q) in [(-55.0, 25.0, 8.0), (-44, 36, 7), (-34, 34, 6), (-28, 44, 8), (-17, 43, 7), (-6, 52, 7), (6, 46, 6), (23, 34, 6), (32, 32, 7)].enumerated() {
        spray(q.0, q.1, q.2, 2, i * 7 + 211)
    }
    if g >= 1 {
        for x in [-56, -49, -44, -36, -31, -26, -19, 21, 27, 34] {
            a.set(mid + x, 0, 0xd63a1a)
            a.set(mid + x + 1, 0, 0xf4512a)
        }
        for x in [-11, -8, -4, 13] { a.set(mid + x, a.soil + 1, 0xf4512a) }
    }
    return a
}

/// Slabs laid from both ends, meeting in the middle when both are 1. Further rows are narrower, as they are further away.
private func path(_ b: Grid, left: Double, right: Double) {
    let stone: [C] = [0x8f979c, 0x9ea6aa, 0x838b91, 0xaab1b4], joint: C = 0x666d73, half = Double(PlantArt.pathHalf)
    func laid(_ x: Int) -> Bool { x < 0 ? Double(-x) >= half * (1 - left) : right > 0 && Double(x) >= half * (1 - right) }
    for y in 0...9 {
        let wide = half - Double(y) * 0.7 - noise(y, 0, 31) * 1.5, course = y <= 3 ? 0 : y <= 6 ? 1 : 2, size = [15, 13, 11][course]
        for x in -Int(wide)...Int(wide) where laid(x) {
            let along = x + 200 + [0, 6, 3][course], slab = along / size
            let c = y == 0 ? 0x798187 : y == 3 || y == 6 || along % size == 0 ? joint : stone[Int(noise(slab, course, 5) * 4)]
            b.set(mid + x, y, y > 0 && c != joint && noise(x, y, 9) > 0.93 ? 0x767e84 : c)
        }
    }
    // A little grass where it ends, and between the slabs.
    for (x, y) in [(-57, 1), (-55, 3), (-54, 6), (-31, 3), (-9, 6), (14, 3), (30, 6), (54, 6), (55, 3), (57, 1)] where laid(x) {
        b.set(mid + x, y, gD)
        b.set(mid + x + 1, y, gM)
        b.set(mid + x, y + 1, gL)
    }
}

/// Back and front, so that the cat can walk between them.
private func pergola(_ g: Double) -> (Grid, Grid) {
    let b = Grid(), a = Grid(), m = Double(mid)
    path(b, left: 0.45 + 0.55 * ramp(g, 0, 0.3), right: g < 0.1 ? 0 : 0.45 + 0.55 * ramp(g, 0, 0.3))
    // It stands on the path, the near side closer to its edge.
    (a.lift, b.lift) = (3, 3)
    let near: [C] = [0x55674f, 0x7b8f73, 0x9fb196], far: [C] = [0x3c4a39, 0x4f604a, 0x62755c], bark: [C] = [0x4a3b33, 0x6b574a, 0x8d7664],
        leaf: [C] = [0x4c7d34, 0x6fa344, 0x9cc95e]
    func post(_ G: Grid, _ x: Int, _ y0: Int, _ h: Int, _ w: Int, _ c: [C]) {
        for y in y0...h { for i in 0..<w { G.set(mid + x + i, y, i == 0 ? c[2] : i == w - 1 ? c[0] : c[1]) } }
        for i in -1...w {
            G.set(mid + x + i, y0, c[0])
            G.set(mid + x + i, y0 + 1, c[1])
        }
    }
    a.soil = 9
    a.half = 48
    let two = g >= 0.1, all = g >= 0.3
    if all {
        post(b, -22, 4, 42, 3, far)
        post(b, 20, 4, 42, 3, far)
        for x in -47...47 {
            b.set(mid + x, 42, far[0])
            b.set(mid + x, 43, far[1])
        }
    }
    for x in all ? [-41, -2, 38] : two ? [-41, 38] : [-41] { post(a, x, 0, 40, 5, near) }
    if all {
        for x in -50...50 {
            a.set(mid + x, 40, near[0])
            a.set(mid + x, 41, near[1])
            a.set(mid + x, 42, near[1])
            a.set(mid + x, 43, near[2])
        }
        for x in stride(from: -46, through: 46, by: 9) { for y in 44...46 { for i in 0...1 { a.set(mid + x + i, y, near[i == 0 ? 2 : 0]) } } }
    }
    // a vine in a pot at each end, wound around its pillar
    for side in two ? [-1.0, 1.0] : [-1.0] {
        let x0 = side < 0 ? -38.5 : 40.5
        let up = 42 * min(1, max(0, (g - 0.05) / 0.45))
        if up > 2 {
            var y = 4.0
            while y < up {
                let t = y / 42, q = sin(y * 0.33) * 2.6, w = sin(y * 0.33 + 2.4) * 2.6
                a.limb((m + x0 + w, y), (m + x0 + sin((y + 1) * 0.33 + 2.4) * 2.6, y + 1), 1.4, 1.3, bark)
                a.limb((m + x0 + q, y), (m + x0 + sin((y + 1) * 0.33) * 2.6, y + 1), 2.8 - t, 2.8 - t, bark)
                y += 1
            }
            if g < 0.95 {
                for i in 0..<Int(up / 4) {
                    let y = 6 + Double(i) * 4, d = i % 2 == 0 ? -1.0 : 1
                    for q in 2...5 {
                        a.dot(m + x0 + d * Double(q), y + Double(q) * 0.4, leaf[1])
                        a.dot(m + x0 + d * Double(q), y + Double(q) * 0.4 + 1, leaf[2])
                    }
                }
            }
        }
        let c = mid + Int(x0.rounded(.down)) + 1
        for y in 0...5 {
            let w = y >= 4 ? 7 : 5 + y / 3
            for x in -w...w { a.set(c + x, y, x == w || y == 3 ? 0x7d1226 : x < -w + 2 ? 0xdd4a62 : 0xc41e3a) }
        }
        for x in -5...5 { a.set(c + x, 6, 0x4a3328) }
        if up <= 2 {
            a.set(c, 7, 0x5d4033)
            a.set(c, 8, 0x8bc34a)
        }
    }
    guard g >= 0.4 else { return (b, a) }
    let full = g >= 1, spread = min(1, (g - 0.2) / 0.6)
    func tuft(_ G: Grid, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ seed: Int) {
        for j in Int(-ry)...Int(ry) {
            for i in Int(-rx)...Int(rx) {
                let d = hypot(Double(i) / rx, Double(j) / ry)
                guard d <= 1 + (noise((i + 90) / 2, (j + 90) / 2, seed) - 0.5) * 0.6, noise(i, j, seed + 2) < 0.8 else { continue }
                let v = Double(j) / ry * 0.7 + (noise(i / 2, j, seed + 1) - 0.5)
                G.dot(m + x + Double(i), y + Double(j), v > 0.35 ? leaf[2] : v > -0.3 ? leaf[1] : leaf[0])
            }
        }
    }
    // layers from the back to the front, paler as they come nearer
    func chain(_ G: Grid, _ x: Double, _ y: Double, _ len: Double, _ tone: Int) {
        let L = Int(len * (full ? 1 : 0.4)),
            pal: [C] = [[0x8470bd, 0x6b57a6, 0x54418c, 0x3f2f70], [0xb7a2ea, 0x967dd6, 0x765bbd, 0x583f9b], [0xe6dcff, 0xbfa8f4, 0x9a7ee2, 0x7253bd]][tone]
        for i in 0...L {
            let t = Double(i) / Double(max(1, L)), wide = (full ? 3.6 : 2) * min((Double(i) + 1) / 4, 1 - pow(t, 1.8) * 0.85), cx = m + x + sin(Double(i) * 0.3 + x) * 0.7
            for j in Int(-wide - 0.5)...Int(wide + 0.5) where abs(Double(j)) <= wide + (noise(j + Int(x) * 7 + 500, i, 4) - 0.55) * 1.3 {
                let n = noise(j + Int(x) * 5 + 400, i, 6) - 0.5, v = t * 2.3 + Double(j) / max(1, wide) * 0.55 + n * 1.4
                let q = v < 0.45 ? 0 : v < 1.15 ? 1 : v < 2.05 ? 2 : 3
                G.dot(cx + Double(j), y - Double(i), full ? pal[q] : [leaf[2], pal[1], pal[2], pal[3]][q])
            }
        }
    }
    func inside(_ x: Double) -> Bool { spread >= 1 || abs(x) > 52 * (1 - spread) }
    for i in 0..<11 {
        let x = -47 + Double(i) * 9.4
        if inside(x) { tuft(b, x, 50, 8, 4, i * 5) }
    }
    if g >= 0.65 {
        for i in 0..<16 {
            let x = -51 + Double(i) * 6.8
            chain(b, x, 50 + noise(i, 1) * 3, 14 + noise(i, 2) * 11, 0)
        }
    }
    for i in 0..<12 {
        let x = -50 + Double(i) * 9.1
        if inside(x) { tuft(a, x, 50 + noise(i, 7) * 3, 8, 4.5, i * 5 + 70) }
    }
    if g >= 0.65 {
        for i in 0..<17 {
            let x = -53 + Double(i) * 6.6
            chain(a, x, 58 + noise(i, 3) * 7 + sin(x * 0.13) * 2.5 - abs(x) * 0.12, 14 + noise(i, 4) * 7, 1)
        }
        for i in 0..<7 { tuft(a, -45 + Double(i) * 15 + noise(i, 9) * 4, 60 + noise(i, 10) * 4 - abs(-45 + Double(i) * 15) * 0.12, 4.5, 2.6, i * 5 + 140) }
        for i in 0..<18 {
            let x = -54 + Double(i) * 6.4
            chain(a, x, 53 + noise(i, 5) * 7 + sin(x * 0.13) * 2 - abs(x) * 0.09, [24, 15, 20, 12, 27, 17][i % 6] + noise(i, 6) * 4, 2)
        }
        for i in 0..<6 { tuft(a, -40 + Double(i) * 16 + noise(i, 8) * 5, 55, 3.6, 1.8, i * 5 + 190) }
    }
    if full {
        for x in [-33, -27, -14, -9, 8, 15, 27, 33] {
            b.set(mid + x, abs(x) % 5 - 2, 0xbfa8f4)
            b.set(mid + x + 1, abs(x) % 5 - 2, 0x9a7ee2)
        }
    }
    return (b, a)
}

private func glowshroom(_ g: Double, _ night: Bool = false) -> Grid {
    let a = Grid()
    a.pot(12, 6)
    let s = a.soil
    let cap: [C] = night ? [0x4fd66a, 0x8df58a, 0xd6ffc4] : [0x75694f, 0xa39471, 0xcbbf98], stem: C = night ? 0x9be8a0 : 0xb9ad8a
    func p(_ x: Int, _ y: Int, _ c: C) { night ? a.shine(x, y, c) : a.set(x, y, c) }
    func one(_ x: Int, _ h: Int, _ r: Int, _ lean: Int) {
        for y in 1...max(1, h) { p(mid + x + (y > h / 2 ? lean : 0), s + y, stem) }
        let X = mid + x + lean
        for d in -r...r { p(X + d, s + h, cap[0]) }
        if r > 1 { for d in -r...r { p(X + d, s + h + 1, d < 0 ? cap[2] : cap[1]) } }
        if r > 3 { for d in -(r - 1)...(r - 1) { p(X + d, s + h + 2, d < 1 ? cap[2] : cap[1]) } }
        let q = r > 3 ? r - 2 : r - 1
        for d in -q...q { p(X + d, s + h + (r > 3 ? 3 : r > 1 ? 2 : 1), d <= 0 ? cap[2] : cap[1]) }
    }
    let all: [(Int, Double, Int, Int, Double)] = [
        (1, 15, 4, 0, 0), (-6, 11, 3, -1, 0.1), (7, 12, 3, 1, 0.15), (-2, 8, 3, -1, 0.25), (4, 7, 2, 1, 0.3), (-10, 5, 2, -1, 0.45), (11, 6, 2, 1, 0.5),
        (-7, 3, 2, 0, 0.55), (8, 2, 1, 0, 0.6), (0, 3, 2, 0, 0.5),
    ]
    for f in all where g >= f.4 {
        let k = 0.2 + 0.8 * ramp(g, f.4 - 0.2, 1)
        one(f.0, Int((f.1 * k).rounded()), g < 0.1 ? 1 : k < 0.5 ? 1 : k < 0.8 ? min(2, f.2) : f.2, f.3)
    }
    return a
}

private func spiderLily(_ g: Double) -> Grid {
    let a = Grid()
    a.pot(17, 7)
    let s = Double(a.soil)
    // back row first, and a little darker
    for (x0, tall, late, back) in [
        (-13.0, 23.0, 0.05, true), (13, 24, 0.08, true), (0, 29, 0, true), (-20, 15, 0.12, false), (20, 16, 0.15, false), (-7, 17, 0.03, false), (7.5, 18, 0.1, false),
    ] as [(Double, Double, Double, Bool)] {
        let foot = Double(mid) + x0 * 0.68, cx = Double(mid) + x0 * (0.75 + 0.25 * g)
        if g < 0.1 {
            if !back || x0 == 0 { a.sprite([".g.", "DCC", "DCC"], ["g": 0xa5d66b, "C": 0x8a5a4a, "D": 0x643c30], foot, s + 2) }
            continue
        }
        let G = max(0.1, g - late * (g < 1 ? 1 : 0)), cy = s + 3 + (tall - 3) * ramp(G, 0, 0.85)
        a.line((foot, s + 1), (cx, cy), back ? gD : gM)
        if !back { a.line((foot + 1, s + 1), (cx + 1, cy), gD) }
        let open = ramp(G, 0.62, 1), red: C = back ? 0xc71f34 : 0xe8304a, dark: C = back ? 0x86101f : 0x9c1428, lite: C = back ? 0xe8505c : 0xff7d80
        if open <= 0 {
            a.sprite([".r.", "rRr", "rRr", ".g."], ["r": 0xa81e2c, "R": 0xd93040, "g": gM], cx, cy + 2)
            continue
        }
        if g < 1 {
            for (x, y) in [(-3.0, 2.0), (-1.5, 4), (1.5, 4), (3, 2)] {
                a.line((cx, cy), (cx + x, cy + y), 0xb8202e)
                a.sprite(["R", "R", "r"], ["R": 0xf0485a, "r": 0xc4243a], cx + x, cy + y + 1)
            }
            continue
        }
        for d in [-1.0, -0.72, -0.36, 0.36, 0.72, 1.0] {
            var l = (cx, cy)
            for i in 1...10 {
                let t = Double(i) / 10, q = (cx + d * 10.5 * sin(t * .pi / 2), cy + (1 - abs(d) * 0.75) * 8 * t + 5.5 * pow(t, 2.2))
                a.line(l, q, t > 0.75 ? lite : red)
                l = q
            }
            a.dot(l.0, l.1, 0xffe0a8)
        }
        for d in [-1.0, -0.66, -0.33, 0, 0.33, 0.66, 1.0] {
            var l = (cx, cy + 1)
            for i in 1...8 {
                let t = Double(i) / 8, q = (cx + d * 7.5 * sin(t * 1.9), cy + 1 + (1.15 - abs(d) * 0.5) * 5.5 * sin(t * 3.2))
                a.line(l, q, t < 0.3 ? dark : t < 0.75 ? red : lite)
                if t > 0.2, t < 0.7 { a.dot(q.0, q.1 - 1, red) }
                l = q
            }
        }
    }
    return a
}

private let trapOpen = ["t.t...t.t", "Gt.....tG", "GRt...tRG", "GRR...RRG", ".GRr.rRG.", "..GrrrG..", "...GGG..."]
private let trapShut = ["..t.t.t..", ".tGtGtGt.", ".GGLGGGG.", ".GLLGGGD.", ".GGLGGDD.", "..GGGDD..", "...GDD..."]
private let smallOpen = ["t...t", "GR.RG", "GrrrG", ".GGG."], smallShut = [".t.t.", "tGGGt", "GLGGD", ".GGD."]

private func flytrap(_ g: Double, _ shut: Bool = false) -> Grid {
    let a = Grid()
    a.pot(13, 6)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), k = 0.35 + 0.65 * g, pal: [Character: C] = ["t": 0xd6e89a, "G": 0x7db648, "D": gD, "L": 0xb0dc7c, "R": 0xe8506a, "r": 0xb52a48]
    let traps: [(Double, Double, Bool, Double)] = [
        (-9, 19, true, 0.3), (9, 20, true, 0.35), (0, 26, true, 0.2), (-18, 12, true, 0.5), (18, 13, true, 0.55), (-5.5, 11, true, 0.4), (5.5, 12, true, 0.45),
        (-13, 4, true, 0.6), (13, 4.5, true, 0.65), (0, 4, true, 0.15),
    ]
    for f in traps where g > f.3 - 0.1 {
        let x = Double(mid) + f.0 * k, y = s + f.1 * k
        var last = (Double(mid) + f.0 * 0.2, s + 1)
        for i in 1...8 {
            let t = Double(i) / 8, q = (Double(mid) + f.0 * k * (0.2 + 0.8 * t), s + 1 + (f.1 * k - 3) * sin(t * .pi / 2))
            a.line(last, q, gM)
            if t < 0.75 {
                a.dot(q.0, q.1 + 1, gL)
                a.dot(q.0 + 1, q.1, gD)
            }
            last = q
        }
        a.sprite(g >= 0.7 ? (shut ? trapShut : trapOpen) : smallOpen, pal, x, y + (g >= 0.7 ? 2 : 1))
    }
    return a
}

private func waterLily(_ g: Double, _ night: Bool = false) -> Grid {
    let a = Grid()
    let w = Double(mid)
    // a glass bowl on a red foot
    for (y, h) in [(0, 11), (1, 10), (2, 8)] { for x in -h...h { a.set(mid + x, y, x == h || y == 2 ? 0x7d1226 : x < -h + 3 ? 0xdd4a62 : 0xc41e3a) } }
    func half(_ y: Int) -> Int {
        let t = (Double(y) - 15) / 15
        return Int((sqrt(max(0, 1 - t * t)) * 22).rounded())
    }
    let top = 22, surface = 20
    a.soil = surface
    a.half = 23
    for y in 3...top {
        let h = max(9, half(y))
        for x in -h...h {
            let edge = abs(x) >= h - 0
            a.set(
                mid + x, y,
                edge
                    ? 0xa9c9d6
                    : y > surface
                        ? 0xdcecf1
                        : y == surface ? 0xd3f0f6 : y < 6 ? [0xc9b48e, 0xa89070, 0xe0d0ae, 0x8d7a5e][Int(noise(x / 2, y / 2, 3) * 4)] : y < 11 ? 0x6fb3cc : 0x8cc8dc)
        }
    }
    for x in -(max(9, half(top)) + 1)...(max(9, half(top)) + 1) { a.set(mid + x, top + 1, 0xeaf5f8) }
    for (x, y) in [(-14, 15), (-14, 14), (-15, 13), (-15, 12), (-14, 11), (-12, 17), (-13, 16)] { a.set(mid + x, y, 0xf4fcff) }
    if g >= 0.3 { a.sprite(["f..OOO.", "ffOOOKO", "fOOOOOw", "f..OwO."], ["O": 0xf58220, "f": 0xffb35c, "K": 0x2a1a10, "w": 0xffd9a8], w + 6, 9) }
    if g < 0.1 {
        for x in [-6, 1, 7] {
            a.set(mid + x, 6, gM)
            a.set(mid + x, 7, gL)
            a.set(mid + x, 8, gX)
        }
        return a
    }
    let k = ramp(g, 0.1, 0.7)
    for x in [-9.0, -3, 4, 10] { a.line((w + x * 0.4, 6), (w + x, 6 + Double(surface - 6) * k), gD) }
    guard g >= 0.4 else { return a }
    let z = g < 0.65 ? 0.75 : 1.0
    // leaves lying flat on the water, just over the rim
    func pad(_ x: Double, _ r: Double, _ y: Double = 2) {
        for i in Int(-r)...Int(r) {
            let e = abs(Double(i)) > r - 1.5, X = w + x + Double(i), Y = Double(top) + y
            a.dot(X, Y + 1, e ? gL : i % 4 == 0 ? gL : gX)
            if !e { a.dot(X, Y + 2, i < 0 ? gX : gL) }
            a.dot(X, Y, i < 0 ? gM : gD)
            if !e { a.dot(X, Y - 1, 0x2c5a2a) }
        }
    }
    pad(-17, 5 * z, 1)
    pad(17, 5 * z, 1)
    pad(-5, 6 * z)
    pad(8, 5 * z)
    guard g >= 0.65 else { return a }
    func star(_ x: Double, _ y: Double, _ z: Double) {
        let cx = w + x, cy = Double(top) + y, far: [C] = [0xffc48a, 0xf98d70, 0xe8606a, 0xb83f58], near: [C] = [0xfff2d8, 0xffd0b0, 0xfb9a86, 0xd05a66]
        a.line((cx, Double(top) + 3), (cx, cy), gM, 2)
        for d in [-66.0, 66, -34, 34, 0] { a.petal(cx, cy, d, 12 * z, 2.7 * z, far) }
        for j in 0...2 {
            for i in Int(-3 * z)...Int(3 * z) { a.dot(cx + Double(i), cy + (4.6 + Double(j)) * z, j == 2 ? 0xffe680 : (i + j + 20) % 2 == 0 ? 0xffc62e : 0xe89a1c) }
        }
        for d in [-86.0, 86, -52, 52, -17, 17] { a.petal(cx, cy - 0.5, d, (abs(d) > 80 ? 11 : abs(d) > 40 ? 9 : 5.6) * z, 2.5 * z, near) }
    }
    func bud(_ x: Double, _ y: Double) {
        a.line((w + x, Double(top) + 3), (w + x, Double(top) + y), gM)
        a.sprite(["..T..", ".TPT.", ".TPg.", "gTPgg", "gPLgg", ".ggg."], ["T": 0xe8606a, "P": 0xf98d70, "L": 0xffd0b0, "g": gM], w + x, Double(top) + y + 2)
    }
    if g >= 1, !night {
        star(-9, 5, 1.12)
        star(12, 6, 0.88)
        bud(2.5, 11)
    } else {
        let u = g < 1 ? 0.7 : 1.0
        bud(-9, 8 * u)
        bud(12, 8 * u)
        bud(2.5, 11 * u)
    }
    return a
}

private func queen(_ g: Double, _ night: Bool = false) -> Grid {
    let a = Grid()
    a.pot(14, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), k = 0.25 + 0.75 * ramp(g, 0, 0.85)
    func stem(_ x0: Double, _ dx: Double, _ h: Double, _ turn: Double) -> [(Double, Double)] {
        var pts: [(Double, Double)] = []
        let n = 80
        for i in 0...n {
            let t = Double(i) / Double(n), x = Double(mid) + x0 + dx * k * pow(t, 1.3), y = s + 1 + h * k * sin(t * turn), wave = abs(sin(t * h * k * 0.33))
            pts.append((x, y))
            let w = 0.6 + 1.4 * wave * min(1, (1 - t) * 6 + 0.3)
            for j in stride(from: -w, through: w, by: 0.5) {
                let steep = cos(t * turn) * h > abs(dx) * 0.8
                a.dot(steep ? x + j : x + j * 0.5, steep ? y : y + j, abs(j) < 0.4 ? gD : j < 0 ? 0x74b356 : 0x4f8f45)
            }
        }
        return pts
    }
    let arcs: [(Double, Double, Double, Double, Double)] = [
        (-5, -27, 30, 2.3, 0.4), (5, 27, 28, 2.35, 0.3), (-2, -15, 41, 1.95, 0.1), (2, 15, 43, 1.9, 0.2), (0, 1, 48, 1.5, 0),
    ]
    var tips: [(Double, Double)] = []
    for r in arcs where g > r.4 { tips.append(stem(r.0, r.1, r.2, r.3)[70]) }
    guard g > 0.6 else { return a }
    func bud(_ x: Double, _ y: Double) {
        a.line((x, y), (x, y - 3), 0xc98a7a)
        a.sprite([".p.", "pWp", "pWW", "pWW", ".W."], ["p": 0xd89a94, "W": 0xf4ecdf], x, y - 6)
    }
    func bloom(_ x: Double, _ y: Double, _ z: Double) {
        let sepal: [C] = [0xe0b3a6, 0xe0b3a6, 0xf0cfc4, 0xc99488], outer: [C] = [0xe8edfa, 0xf8faff, 0xffffff, 0xb9c5e4],
            inner: [C] = [0xfff6d2, 0xffffff, 0xffffff, 0xcdd6ee]
        for i in 0..<11 { a.petal(x, y, Double(i) * 360 / 11 + 8, 10.5 * z, 1, sepal, 1, true) }
        for i in 0..<9 { a.petal(x, y, Double(i) * 40 + 20, 8.6 * z, 2.3 * z, outer, 1, true) }
        for i in 0..<7 { a.petal(x, y, Double(i) * 360 / 7, 6 * z, 2 * z, inner, 1, true) }
        for (i, j, c) in [(0, 0, 0xd9a63a), (1, 0, 0xffd968), (-1, 0, 0xffd968), (0, 1, 0xffd968), (0, -1, 0xffe9a8), (1, 1, 0xfff0b8), (-1, -1, 0xfff0b8)]
            as [(Double, Double, C)]
        { a.shine(Int(x + i), Int(y + j), c) }
    }
    for (i, p) in tips.enumerated() { if g >= 1, night { bloom(p.0, p.1 - 2, i == 4 ? 1.1 : i < 2 ? 0.95 : 1) } else if i != 4 || g >= 1 { bud(p.0, p.1) } }
    return a
}
