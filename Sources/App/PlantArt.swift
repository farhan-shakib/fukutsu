import CoreGraphics
import Foundation

/// A plant at one moment of its life, ready to be shown.
struct PlantPicture {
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
        case .ixora: [0xc4261a, 0xee4129, 0xff6a47]
        case .hibiscus: [0xc3141f, 0xe8262b, 0xff5a4c]
        case .bougainvillea: [0xbb1b74, 0xe0318c, 0xff70b4]
        case .prideOfIndia: [0x9a44b4, 0xc06cd2, 0xf6d0f5]
        case .goldenShower: [0xf5c122, 0xffdf4a, 0xfff3a2]
        case .kadam: [0xe39a1e, 0xffc540, 0xfff3cf]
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
        let front = grid(p, Double(step) / 100, night: dark, shut: shut)
        let b = front.bounds, m = PixelGrid.middle, h = PixelGrid.height
        let image = front.image(halo: p == .glowshroom ? 0x7dff8c : 0xcfdcff)
        let pot = CGRect(x: m - front.half, y: 0, width: front.half * 2 + 1, height: front.soil + 1)
        let out = PlantPicture(
            front: image, pot: front.image(halo: nil)?.cropping(to: CGRect(x: pot.minX, y: CGFloat(h) - pot.maxY, width: pot.width, height: pot.height)),
            potFrame: pot, sides: b.x.lowerBound - m...b.x.upperBound - m, top: b.y.upperBound, soil: front.soil)
        kept[key] = out
        return out
    }

    private static var small: [String: CGImage] = [:]

    /// All of it in one picture, cut to the space the grown plant needs, or `tight` around it as it is now.
    static func thumbnail(_ p: Plant, _ part: Double, tight: Bool = false, night: Bool = false) -> CGImage? {
        let dark = night && part >= 1, key = "\(p.rawValue) \(Int(part * 100)) \(tight) \(dark)"
        if let s = small[key] { return s }
        let front = grid(p, Double(Int(part * 100)) / 100, night: dark, shut: false), full = picture(p, tight ? part : 1, night: dark)
        let image = front.image()?.cropping(
            to: CGRect(x: PixelGrid.middle + full.sides.lowerBound, y: PixelGrid.height - 1 - full.top, width: full.sides.count, height: full.top + 1))
        small[key] = image
        return image
    }

    private static func grid(_ p: Plant, _ g: Double, night: Bool, shut: Bool) -> PixelGrid {
        switch p {
        case .mushroom: mushroom(g)
        case .rainLily: rainLily(g)
        case .catGrass: catGrass(g)
        case .crocus: crocus(g)
        case .hyacinth: hyacinth(g)
        case .paperwhite: paperwhite(g)
        case .marigold: marigold(g)
        case .sunflower: sunflower(g)
        case .chrysanthemum: chrysanthemum(g)
        case .wisteria: wisteria(g)
        case .cherry: TreeArt.grid(part: g)
        case .krishnochura: krishnochura(g)
        case .ixora: ixora(g)
        case .hibiscus: hibiscus(g)
        case .bougainvillea: bougainvillea(g)
        case .prideOfIndia: prideOfIndia(g)
        case .goldenShower: goldenShower(g)
        case .kadam: kadam(g)
        case .glowshroom: glowshroom(g, night)
        case .spiderLily: spiderLily(g)
        case .flytrap: flytrap(g, shut)
        case .waterLily: waterLily(g, night)
        case .queen: queen(g, night)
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
    a.pot(11, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), m = Double(mid)
    if g < 0.2 {
        sapling(a, 0.5 + g * 3, [0x2f6b2c, 0x4d9440, 0x82bf58])
        return a
    }
    let k = (0.25 + 0.75 * g) * 0.62, bark: [C] = [0x3f322b, 0x5f4d41, 0x86705f], far: [C] = [0x2e2520, 0x43362f, 0x574840]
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
        for x in [-35, -30, -24, -19, -15, 14, 18, 22] {
            a.set(mid + x, 0, 0xd63a1a)
            a.set(mid + x + 1, 0, 0xf4512a)
        }
        for x in [-8, -5, 8] { a.set(mid + x, a.soil + 1, 0xf4512a) }
    }
    return a
}

/// Climbs out of a pot at the left end, runs along the top of the fence and hangs over it.
private func wisteria(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid), full = g >= 1
    (a.soil, a.half) = (5, 28)
    let wood: [C] = [0x55674f, 0x7b8f73, 0x9fb196], bark: [C] = [0x4a3b33, 0x6b574a, 0x8d7664], leaf: [C] = [0x4c7d34, 0x6fa344, 0x9cc95e]
    let climbed = ramp(g, 0.04, 0.25), end = -19 + 46 * ramp(g, 0.2, 0.6)
    func tuft(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ seed: Int) {
        for j in Int(-ry - 1)...Int(ry + 1) {
            for i in Int(-rx - 1)...Int(rx + 1) {
                let d = hypot(Double(i) / rx, Double(j) / ry)
                guard d <= 1 + (noise((i + 90) / 2, (j + 90) / 2, seed) - 0.5) * 0.6, noise(i, j, seed + 2) < 0.85 else { continue }
                let v = Double(j) / ry * 0.7 + (noise(i / 2, j, seed + 1) - 0.5)
                a.dot(m + x + Double(i), y + Double(j), v > 0.35 ? leaf[2] : v > -0.3 ? leaf[1] : leaf[0])
            }
        }
    }
    // hanging flowers; tone 0 is behind the fence, 2 is nearest
    func chain(_ x: Double, _ y: Double, _ len: Double, _ tone: Int) {
        let L = Int(len * (full ? 1 : 0.45)),
            pal: [C] = [[0x8470bd, 0x6b57a6, 0x54418c, 0x3f2f70], [0xb7a2ea, 0x967dd6, 0x765bbd, 0x583f9b], [0xe6dcff, 0xbfa8f4, 0x9a7ee2, 0x7253bd]][tone]
        for i in 0...L {
            let t = Double(i) / Double(max(1, L)), wide = (full ? 2.3 : 1.2) * min((Double(i) + 1) / 3, 1 - pow(t, 1.8) * 0.8), cx = m + x + sin(Double(i) * 0.4 + x) * 0.5
            for j in Int(-wide - 0.5)...Int(wide + 0.5) where abs(Double(j)) <= wide + (noise(j + Int(x) * 7 + 500, i, 4) - 0.55) * 0.9 {
                let v = t * 2.3 + Double(j) / max(1, wide) * 0.5 + (noise(j + Int(x) * 5 + 400, i, 6) - 0.5) * 1.3
                let q = v < 0.45 ? 0 : v < 1.15 ? 1 : v < 2.05 ? 2 : 3
                a.dot(cx + Double(j), y - Double(i), full ? pal[q] : [leaf[2], pal[1], pal[2], pal[3]][q])
            }
        }
    }
    if g >= 0.65 { for i in 0..<10 { chain(-25 + Double(i) * 5.6, 22 + noise(i, 1) * 2, 8 + noise(i, 2) * 5, 0) } }

    for y in [6, 7, 14, 15] { for x in -27...27 { a.set(mid + x, y, y % 2 == 0 ? wood[0] : wood[1]) } }
    for x in stride(from: -24, through: 22, by: 5) {
        for y in 1...18 { for i in 0...2 { a.set(mid + x + i, y, wood[2 - i]) } }
        a.set(mid + x + 1, 19, wood[2])
    }
    for x in [-28, 26] {
        for y in 0...20 { for i in 0...2 { a.set(mid + x + i, y, wood[2 - i]) } }
        for i in -1...3 where abs(x + i) <= 28 { a.set(mid + x + i, 21, i < 1 ? wood[2] : wood[1]) }
    }

    // the vine, up one picket and along the top
    let top = 18.0
    var y = 5.0
    while climbed > 0, y < 5 + (top - 5) * climbed {
        a.limb((m - 19 + sin(y * 0.55) * 1.6, y), (m - 19 + sin((y + 1) * 0.55) * 1.6, y + 1), 1.8, 1.8, bark)
        y += 1
    }
    if g > 0.2 {
        var x = -19.0
        while x < end {
            a.limb((m + x, top + sin(x * 0.4) * 1.1), (m + x + 1, top + sin((x + 1) * 0.4) * 1.1), 1.7, 1.6, bark)
            x += 1
        }
    }
    if g < 0.95 {
        for i in 0..<Int((top - 5) * climbed / 3) {
            let d = i % 2 == 0 ? -1.0 : 1, y = 7 + Double(i) * 3
            for q in 1...3 { a.dot(m - 19 + d * Double(q + 1), y + Double(q) * 0.4, leaf[q == 3 ? 2 : 1]) }
        }
    }
    // the pot
    for y in 0...4 {
        let w = y >= 3 ? 6 : 4 + y / 2
        for x in -w...w { a.set(mid - 19 + x, y, x == w || y == 2 ? 0x7d1226 : x < -w + 2 ? 0xdd4a62 : 0xc41e3a) }
    }
    for x in -4...4 { a.set(mid - 19 + x, 5, 0x4a3328) }
    if g < 0.04 { a.set(mid - 19, 6, leaf[1]) }

    for i in 0..<10 {
        let x = -24 + Double(i) * 5.4, far = x < -19 ? -19 + (-19 - x) * 2 : x
        if g > 0.25, far <= end { tuft(x, 20 + noise(i, 7) * 2, 4 + noise(i, 8), 2.6, i * 5 + 70) }
    }
    if g >= 0.65 {
        // Higher in the middle, with ends of uneven length.
        func over(_ x: Double) -> Double { 3.2 * (1 - pow(x / 29, 2)) + sin(x * 0.45) * 0.8 }
        for i in 0..<9 {
            let x = -22 + Double(i) * 5.5
            tuft(x, 23 + over(x) * 0.7, 4.2, 2.8, i * 5 + 230)
        }
        for i in 0..<15 {
            let x = -26 + Double(i) * 3.75
            chain(x, 25.5 + over(x) + noise(i, 3) * 1.5, 9 + noise(i, 4) * 4, 1)
        }
        for i in 0..<5 {
            let x = -19 + Double(i) * 9.6 + noise(i, 9) * 3
            tuft(x, 26.5 + over(x), 2.6, 1.3, i * 5 + 140)
        }
        for i in 0..<14 {
            let x = -26 + Double(i) * 4
            chain(x, 22 + over(x) + noise(i, 5) * 2.5, [13, 8, 11, 6, 14, 9, 7][i % 7] + noise(i, 6) * 2, 2)
        }
        for i in 0..<3 { tuft(-14 + Double(i) * 13 + noise(i, 8) * 3, 24, 2, 1, i * 5 + 190) }
    }
    if full {
        for x in [-10, -3, 5, 12, 19] {
            a.set(mid + x, 0, 0xbfa8f4)
            a.set(mid + x + 1, 0, 0x9a7ee2)
        }
    }
    return a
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

// MARK: The six from Bengal's gardens

/// Boughs by points measured from the soil. `k` is how big the plant is by now.
private func boughs(_ a: Grid, _ p: [(Double, Double)], _ w0: Double, _ w1: Double, _ c: [C], _ k: Double) {
    let m = Double(mid), s = Double(a.soil), n = Double(p.count - 1)
    for i in 1..<p.count {
        a.limb((m + p[i - 1].0 * k, s + p[i - 1].1 * k), (m + p[i].0 * k, s + p[i].1 * k), (w0 + (w1 - w0) * Double(i - 1) / n) * k, (w0 + (w1 - w0) * Double(i) / n) * k, c)
    }
}
/// Leaves spread around the end of a twig.
private func fan(_ a: Grid, _ x: Double, _ y: Double, from: Double, step: Double, _ count: Int, _ len: Double, _ wide: Double, _ spread: Double, _ c: [C], _ seed: Int) {
    for q in 0..<count { a.petal(x, y, from + Double(q) * step + (noise(q, seed) - 0.5) * spread, len * (0.8 + noise(q, seed, 2) * 0.4), wide, c) }
}
/// Small at first, and all of it a little before the last day.
private func grownSize(_ g: Double) -> Double { 0.34 + 0.66 * ramp(g, 0.12, 0.9) }

private func ixora(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid)
    a.pot(13, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    if g < 0.2 {
        sapling(a, 0.4 + g * 3, [0x2f6a30, 0x458a3c, 0x72b352])
        return a
    }
    let s = Double(a.soil), k = grownSize(g), bark: [C] = [0x3f2f26, 0x5e483a, 0x7d6350]
    let far: [C] = [0x1c3d24, 0x25502c, 0x2f6435, 0x1a3520], near: [C] = [0x2a5f30, 0x3b7f3a, 0x62a84c, 0x23502a], tip: [C] = [0x4d9440, 0x7cc058, 0xa9dc78, 0x3f7a35]
    let red: [C] = [0x8a170f, 0xc4261a, 0xee4129, 0xff6a47, 0xffb08a]
    for (x0, x1, y1) in [(-3.0, -11.0, 18.0), (-1, -4, 27), (0, 3, 30), (2, 10, 22), (3, 15, 15), (-3, -15, 11)] { boughs(a, [(x0, 0), (x1, y1)], 2.2, 1.2, bark, k) }
    // pairs of glossy leaves
    func pairs(_ at: [(Double, Double)], _ key: Int, _ turn: Double, _ len: Double, _ c: [C]) {
        for (i, q) in at.enumerated() {
            for d in [-62.0, 62, -112, 112, 0] {
                a.petal(m + q.0 * k, s + 1 + q.1 * k, d + (noise(i, key) - 0.5) * turn, (d == 0 ? len * 0.8 : len) * (0.5 + 0.5 * k), 1.5, c)
            }
        }
    }
    pairs([(-14, 7), (-7, 5), (0, 5), (7, 5), (14, 8), (-17, 13), (-10, 13), (-3, 13), (4, 13), (11, 13), (17, 14), (-14, 20), (-7, 20), (0, 21), (7, 20), (13, 20), (-9, 27), (-2, 28), (5, 28), (10, 26), (1, 33)], 3, 50, 5.4, far)
    pairs([(-16, 10), (-9, 8), (-2, 9), (5, 8), (12, 10), (-12, 16), (-5, 17), (3, 17), (9, 16), (16, 18), (-8, 23), (0, 24), (8, 24), (-4, 30), (4, 31)], 4, 60, 4.8, near)
    pairs([(-19, 15), (-16, 21), (19, 11), (-6, 12), (6, 12), (13, 15), (0, 19), (-1, 35)], 5, 60, 3.4, tip)
    // A dome of small stars. Each is a plus, and pluses fit together without gaps.
    func dome(_ x: Double, _ y: Double, _ r: Double, _ seed: Int) {
        let R = Int(r * 1.4 + 3), X = m + x * k, Y = s + y * k
        func inside(_ i: Int, _ j: Int, _ grow: Double) -> Bool { hypot(Double(i) / (r * 1.35 + grow), Double(j) / ((j < 0 ? r * 0.7 : r) + grow)) <= 1 }
        for j in -R...R { for i in -R...R where inside(i, j, 0.5) { a.dot(X + Double(i), Y + Double(j) - 1, red[0]) } }
        for u in -R...R {
            for v in -R...R {
                let i = 2 * u - v, j = u + 2 * v
                guard inside(i, j, -0.3) else { continue }
                let light = Double(j) / r * 0.8 - Double(i) / r * 0.25 + (noise(u + 50, v + 50, seed) - 0.5) * 1.1, t = light > 0.35 ? 3 : light > -0.35 ? 2 : 1
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { a.dot(X + Double(i + dx), Y + Double(j + dy), dx == 1 || dy == -1 ? red[max(1, t - 1)] : red[t]) }
                a.dot(X + Double(i), Y + Double(j), t == 1 ? red[0] : red[4])
            }
        }
    }
    guard g >= 0.65 else { return a }
    for (i, q) in [(-11.0, 30.0, 4.4), (10, 31, 4.6), (0, 35, 5), (-18, 19.5, 3.8), (18, 22, 4.4), (17, 13.5, 4), (-1, 25, 3.6), (7.5, 9, 4.2), (-11.5, 9.5, 3.8)].enumerated() {
        if g >= 0.95 { dome(q.0, q.1, q.2, i * 5 + 3) } else if i % 2 == 0 { dome(q.0, q.1, q.2 * 0.5, i * 5 + 3) }
    }
    for (x, y) in [(-6.0, 20.0), (9, 21), (-20, 12)] + (g < 0.95 ? [(10, 31), (-18, 19.5), (17, 13.5)] : []) {
        a.sprite(["r.r", "RrR", ".g."], ["r": red[2], "R": red[1], "g": 0x3b7f3a], m + x * k, s + y * k)
    }
    return a
}

private func hibiscus(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid)
    a.pot(13, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    if g < 0.2 {
        sapling(a, 0.4 + g * 3, [0x2f6a30, 0x458a3c, 0x72b352])
        return a
    }
    let s = Double(a.soil), k = grownSize(g), bark: [C] = [0x47382c, 0x69543f, 0x8b7358]
    let far: [C] = [0x1f4527, 0x2a5a2e, 0x376f38, 0x1b3b22], near: [C] = [0x2f6a30, 0x458a3c, 0x72b352, 0x27572a], tip: [C] = [0x559a42, 0x86c25a, 0xb4e085, 0x3f7a35]
    let red: [C] = [0x7c0a16, 0xc3141f, 0xe8262b, 0xff5a4c], edge: [C] = [0x9a0f1b, 0xd81f28, 0xf43d38, 0xb51421]
    for (x0, x1, y1) in [(-3.0, -12.0, 22.0), (-2, -6, 34), (0, 1, 42), (1, 8, 34), (3, 14, 24), (-3, -15, 12), (3, 13, 12)] { boughs(a, [(x0, 0), (x1, y1)], 2.4, 1.1, bark, k) }
    func bunches(_ at: [(Double, Double)], _ seed: Int, _ len: Double, _ c: [C]) {
        for (i, q) in at.enumerated() {
            for n in 0..<5 {
                let d = -140 + Double(n) * 70 + (noise(n, i + seed, 2) - 0.5) * 46
                a.petal(m + q.0 * k, s + 1 + q.1 * k, d, len * (0.5 + 0.5 * k) * (0.8 + noise(n, i + seed) * 0.4), 1.9, c)
            }
        }
    }
    bunches([(-13, 9), (-6, 7), (1, 7), (8, 7), (14, 10), (-15, 17), (-8, 16), (0, 16), (7, 16), (14, 18), (-14, 25), (-6, 25), (2, 25), (10, 26), (-9, 33), (-1, 34), (7, 34), (-3, 41), (3, 41)], 0, 6, far)
    bunches([(-11, 12), (-3, 11), (5, 11), (12, 13), (-12, 21), (-4, 20), (4, 21), (12, 22), (-9, 29), (0, 30), (8, 30), (-4, 37), (4, 38), (0, 43)], 40, 5, near)
    bunches([(-17, 13), (17, 15), (-16, 29), (0, 46), (11, 37), (-1, 24)], 80, 3.6, tip)
    guard g >= 0.65 else { return a }
    // Five wide petals, a dark throat, and the long stamen with yellow dust.
    func flower(_ x: Double, _ y: Double, _ turn: Double, _ size: Double, _ stamen: Double, _ squash: Double) {
        let X = m + x * k, Y = s + y * k, d = stamen * .pi / 180, long = size > 4 ? 5 : 3
        for q in 0..<5 { a.petal(X, Y - 1, turn + Double(q) * 72, size + 0.6, size * 0.5 + 0.3, [red[0], red[0], red[0], red[0]], squash) }
        for q in 0..<5 { a.petal(X, Y, turn + Double(q) * 72, size, size * 0.52, edge, squash) }
        for q in 0..<5 {
            // a dark line between two petals, and light on each
            let gap = (turn + 36 + Double(q) * 72) * .pi / 180, e = (turn + Double(q) * 72) * .pi / 180
            for n in 1...Int(size) { a.dot(X + sin(gap) * Double(n), Y + cos(gap) * Double(n) * squash, n > 3 ? red[0] : 0x9a0f1b) }
            for n in [0.55, 0.75] { a.dot(X + sin(e) * size * n, Y + cos(e) * size * n * squash, red[3]) }
        }
        for (i, j) in [(0.0, 0.0), (1, 0), (-1, 0), (0, 1), (0, -1)] { a.dot(X + i, Y + j, red[0]) }
        for i in 1...long { a.dot(X + sin(d) * Double(i), Y + cos(d) * Double(i), i < 3 ? 0xff9a8a : 0xffd34d) }
        guard long == 5 else { return }
        a.dot(X + sin(d) * 5 + 1, Y + cos(d) * 5, 0xfff0a0)
        a.dot(X + sin(d) * 4, Y + cos(d) * 4 + 1, 0xfff0a0)
    }
    let flowers = [
        (-15.0, 34.0, 10.0, 5.4, 55.0, 1.0), (-4, 42, 30, 5, -40, 1), (12, 39, 0, 5.4, 60, 0.85), (17, 28, 20, 5.2, 70, 1), (2, 30, 5, 5.8, 35, 1), (-15, 19, 25, 5.8, -50, 1),
        (10, 15, 15, 5.4, 50, 1), (-3, 12, 40, 5, -30, 0.9),
    ]
    let opening = g < 0.95, waiting = flowers.enumerated().filter { $0.offset % 3 != 1 }.map { ($0.element.0, $0.element.1, $0.element.2 - 20) }
    for (x, y, d) in [(-17.0, 26.0, -40.0), (5, 46, 25), (17, 19, 50), (-5, 47, -30)] + (opening ? waiting : []) {
        a.line((m + x * k * 0.75, s + y * k - 4), (m + x * k, s + y * k), 0x458a3c)
        a.petal(m + x * k, s + y * k, d, 4.4, 1.1, [0x3b7f3a, 0xc3141f, 0xff5a4c, 0xa31020])
    }
    for (i, f) in flowers.enumerated() where !opening || i % 3 == 1 { flower(f.0, f.1, f.2, opening ? 3.6 : f.3, f.4, f.5) }
    return a
}

private func bougainvillea(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid), full = g >= 0.95
    (a.soil, a.half) = (5, 26)
    let stone: [C] = [0x8f8272, 0xb3a593, 0xcfc3b1, 0xe2d9ca], teal: [C] = [0x2f5f5b, 0x4c8982, 0x6fada3, 0x93c9bd, 0xb4ddd1], rust: C = 0x8c5b40
    let bark: [C] = [0x4a3529, 0x6d5140, 0x8f6f59], green: [[C]] = [[0x24482a, 0x335f34, 0x447a3f], [0x2f6a30, 0x4b9040, 0x79b957]]
    let pink: [[C]] = [[0x5e0b3a, 0x7d1050, 0x9c1763], [0x8e125a, 0xbb1b74, 0xdb3490], [0xb3176c, 0xe0318c, 0xff70b4]]
    // the doorstep and the frame
    for x in -21...17 {
        a.set(mid + x, 0, stone[0])
        a.set(mid + x, 1, noise(x, 1) < 0.25 ? stone[1] : stone[2])
        a.set(mid + x, 2, stone[3])
    }
    for side in [-19, 11] {
        for y in 3...44 {
            for i in 0...4 {
                let v = noise(side + i, y, 5)
                a.set(mid + side + i, y, (y - 3) % 8 == 7 || i == 4 ? stone[0] : i == 0 ? stone[3] : v < 0.14 ? stone[1] : v > 0.9 ? stone[3] : stone[2])
            }
        }
    }
    for y in 43...48 { for x in -20...16 { a.set(mid + x, y, y == 43 ? stone[0] : y == 48 ? stone[3] : noise(x, y, 6) < 0.15 ? stone[1] : stone[2]) } }
    // Two wings, each with an upper and a lower panel. The paint has come off in places.
    for y in 3...42 {
        for x in -14...10 {
            let wing = x < -2 ? x + 14 : x + 2
            var c = x == -2 ? teal[0] : x == -1 ? teal[4] : noise(x, y / 5, 8) < 0.22 ? teal[3] : teal[2]
            for (low, high) in [(6, 17), (22, 40)] where low...high ~= y && 2...10 ~= wing && x != -2 && x != -1 {
                c = y == high || wing == 2 ? teal[0] : y == low || wing == 10 ? teal[4] : y == high - 1 || wing == 3 ? teal[1] : noise(x, y / 4, 9) < 0.3 ? teal[3] : teal[2]
            }
            if y == 3 || y == 20 || x == -14 || x == 10 { c = teal[1] }
            if noise((x + 40) / 2, y / 3, 10) > (y < 12 ? 0.83 : 0.9), noise(x, y, 11) > (y < 12 ? 0.35 : 0.62) { c = rust }
            a.set(mid + x, y, c)
        }
    }
    for y in 14...28 where noise(1, y, 12) < 0.55 { a.set(mid - 2, y, rust) }
    for x in 2...6 { a.set(mid + x, 19, 0x3a2a22) }
    for (x, y) in [(-4, 24), (-4, 25), (0, 24), (0, 23)] { a.set(mid + x, y, 0x4a3a30) }

    // It climbs up the right side, and then over the door to the left. `way` is how far along that is.
    let climbed = ramp(g, 0.04, 0.62), stem: [(Double, Double)] = [(20, 5), (19, 13), (21, 22), (19, 32), (20, 42), (14, 49), (4, 49), (-6, 49), (-17, 47)]
    func way(_ x: Double, _ y: Double) -> Double { x > 14 ? min(48, y) / 96 : 0.5 + (16 - x) / 76 }
    for i in 1..<stem.count {
        let (p, q) = (stem[i - 1], stem[i]), from = way(p.0, p.1), to = way(q.0, q.1)
        guard climbed > from else { break }
        let t = min(1, (climbed - from) / max(0.01, to - from)), w = i > 5 ? 1.5 : 2.6
        a.limb((m + p.0, p.1), (m + p.0 + (q.0 - p.0) * t, p.1 + (q.1 - p.1) * t), w, w * 0.8, bark)
    }
    func there(_ x: Double, _ y: Double) -> Bool { g > 0.08 && way(x, y) <= climbed + 0.02 }
    func tuft(_ x: Double, _ y: Double, _ r: Double, _ tone: Int, _ seed: Int) {
        guard there(x, y) else { return }
        for j in Int(-r - 1)...Int(r + 1) {
            for i in Int(-r - 2)...Int(r + 2) {
                guard hypot(Double(i) / (r * 1.25), Double(j) / r) <= 1 + (noise((i + 90) / 2, (j + 90) / 2, seed) - 0.5) * 0.8, noise(i, j, seed + 2) < 0.88 else { continue }
                let v = Double(j) / r * 0.6 + noise(i / 2, j / 2, seed + 1) - 0.5
                a.dot(m + x + Double(i), y + Double(j), green[tone][v > 0.3 ? 2 : v > -0.3 ? 1 : 0])
            }
        }
    }
    // A crowd of papery flowers. Until they open it is leaves, and then a few of each.
    func cloud(_ x: Double, _ y: Double, _ rx0: Double, _ ry0: Double, _ tone: Int, _ seed: Int) {
        guard there(x, y) else { return }
        let size = full ? 1 : 0.62 + 0.2 * ramp(g, 0.3, 0.9), rx = rx0 * size, ry = ry0 * size, open = full ? 1 : g >= 0.65 ? 0.35 + (g - 0.65) * 0.6 : 0
        for j in Int(-ry - 1)...Int(ry + 1) {
            for i in Int(-rx - 1)...Int(rx + 1) {
                let e = 1 + (noise((i + 90) / 2, (j + 90) / 2, seed) - 0.5) * 0.65, d = hypot(Double(i) / rx, Double(j) / ry)
                guard d <= e else { continue }
                let v = Double(j) / ry * 0.55 - Double(i) / rx * 0.15 + (noise((i + 90) / 2, (j + 91) / 2, seed + 5) - 0.5) * 1.5 + (noise(i, j, seed + 6) - 0.5) * 0.4
                let shade = v > 0.38 ? 2 : v > -0.28 ? 1 : 0, leaf = noise((i + 92) / 2, (j + 91) / 2, seed + 4)
                if full ? leaf > 0.93 && d > 0.35 : noise((i + 93) / 2, (j + 92) / 2, seed + 7) >= open {
                    a.dot(m + x + Double(i), y + Double(j), green[min(tone, 1)][full ? 1 : shade])
                } else {
                    a.dot(m + x + Double(i), y + Double(j), pink[tone][shade])
                }
            }
        }
        guard full else { return }
        for q in 0..<Int(rx) where noise(q, seed, 10) > 0.72 { a.dot(m + x + (noise(q, seed, 8) - 0.5) * rx * 1.8, y + (noise(q, seed, 9) - 0.5) * ry * 1.7, 0xfff3d6) }
    }
    // hanging sprays that thin out
    func hang(_ x: Double, _ y: Double, _ long: Int, _ seed: Int) {
        guard there(x, y), g >= 0.65 else { return }
        let len = full ? long : long / 2
        for i in 0...len {
            let t = Double(i) / Double(max(1, len)), w = (full ? 2.4 : 1.6) * (1 - t * 0.75), cx = m + x + sin(Double(i) * 0.5 + x) * 0.8
            for j in Int(-w - 1)...Int(w + 1) where abs(Double(j)) <= w + (noise(j + 60, i, seed) - 0.6) {
                let n = noise((j + 60) / 2, i / 2, seed + 1)
                a.dot(cx + Double(j), y - Double(i), n > (full ? 0.86 : 0.5) ? green[1][1] : pink[1][n > 0.55 ? 2 : n > 0.22 ? 1 : 0])
            }
        }
    }
    for (i, q) in [(-17.0, 50.0, 7.0, 4.5), (-6, 53, 8, 5), (6, 54, 8, 5), (17, 52, 7, 6), (22, 42, 5, 6), (22, 30, 4.5, 6), (22, 18, 4.5, 5)].enumerated() { cloud(q.0, q.1, q.2, q.3, 0, i * 9 + 5) }
    for (i, q) in [(-20.0, 47.0, 3.0), (-9, 47, 3), (3, 48, 3), (12, 46, 3.4), (17, 38, 3), (18, 26, 2.8), (18, 14, 2.8), (24, 36, 2.6), (25, 23, 2.6)].enumerated() { tuft(q.0, q.1, q.2, 0, i * 7 + 40) }
    for (i, q) in [(-21.0, 46.0, 9), (-15, 46, 13), (-9, 46, 7), (-4, 46, 5), (2, 46, 9), (8, 46, 12), (13, 45, 16)].enumerated() { hang(q.0, q.1, q.2, i * 11 + 70) }
    for (i, q) in [(-18.0, 49.0, 6.0, 4.0), (-10, 51, 7, 4.6), (-1, 52, 7, 4.6), (8, 52, 7, 5), (16, 49, 7, 5.6), (20, 40, 5.4, 5.4), (18.5, 31, 4.6, 5), (22, 23, 4.6, 5), (20, 14.5, 4.4, 4.2)].enumerated() {
        cloud(q.0, q.1, q.2, q.3, 1, i * 9 + 121)
    }
    for (i, q) in [(-13.0, 47.0, 1.8), (-4, 48.5, 1.8), (12, 45, 2), (24, 45, 1.8), (16, 35.5, 1.8), (25.5, 28, 1.6), (17, 19, 1.8), (24, 12, 1.6)].enumerated() { tuft(q.0, q.1, q.2, 1, i * 7 + 160) }
    for (i, q) in [(-20.0, 51.0, 3.6, 2.4), (-13, 54, 4.4, 2.6), (-3, 56, 5, 2.6), (6, 56.5, 4.6, 2.4), (14, 54, 5, 3), (22, 47, 3.6, 3), (18, 42, 3, 2.6), (23, 34, 3, 2.8), (18, 26, 2.6, 2.4), (24, 18, 2.6, 2.6)].enumerated() {
        cloud(q.0, q.1, q.2, q.3, 2, i * 9 + 201)
    }
    // the pot
    for y in 0...5 {
        let w = y >= 4 ? 6 : 4 + y / 2
        for x in -w...w { a.set(mid + 20 + x, y, x == w || y == 3 ? 0x7d1226 : x < -w + 2 ? 0xdd4a62 : 0xc41e3a) }
    }
    for x in -4...4 { a.set(mid + 20 + x, 6, 0x4a3328) }
    if g < 0.08 { for (x, y) in [(0, 7), (0, 8), (-1, 9), (1, 9)] { a.set(mid + 20 + x, y, green[1][y > 8 ? 2 : 1]) } } else { a.limb((m + 20, 6), (m + 19, 6 + 6 * min(1, climbed * 5)), 2.6, 2.2, bark) }
    if g >= 1 { for (x, y) in [(-16, 3), (-11, 3), (-10, 3), (-5, 3), (1, 3), (2, 3), (7, 3), (-13, 0), (4, 0), (12, 3)] { a.set(mid + x, y, pink[2][(x + 40) % 2 + 1]) } }
    return a
}

/// Jarul: upright sprays of crinkled purple flowers above the leaves.
private func prideOfIndia(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid)
    a.pot(12, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), leaf: [[C]] = [[0x1f4628, 0x2a5a2f, 0x376e38], [0x2f6a30, 0x468d3d, 0x6fb352], [0x3f8038, 0x62a84a, 0x9bd06c]]
    if g < 0.2 {
        sapling(a, 0.5 + g * 3, leaf[1])
        return a
    }
    let k = grownSize(g), full = g >= 0.95, bark: [C] = [0x57473c, 0x85705f, 0xb09a85], dim: [C] = [0x3b3029, 0x55463b, 0x6d5b4d]
    let purple: [[C]] = [[0x4a1c60, 0x662a80, 0x84409c, 0x9a57b0], [0x6f2a8a, 0x9a44b4, 0xc06cd2, 0xdc97e4], [0x8a37a4, 0xb95ccc, 0xdf97e6, 0xf6d0f5]]
    func leaves(_ x: Double, _ y: Double, _ tone: Int, _ seed: Int, _ len: Double) {
        fan(a, m + x * k, s + y * k, from: -150, step: 50, 7, len * (0.45 + 0.55 * k), 1.7, 30, [leaf[tone][0], leaf[tone][1], leaf[tone][2], leaf[tone][0]], seed)
    }
    // A cone that stands up, wide below and thin above, with a bud at the tip.
    func spray(_ x: Double, _ y: Double, _ high0: Double, _ wide0: Double, _ lean: Double, _ tone: Int, _ seed: Int) {
        let high = full ? high0 : high0 * 0.5, wide = full ? wide0 : wide0 * 0.55, X = m + x * k, Y = s + y * k
        for j in 0...Int(high) {
            let t = Double(j) / high, w = wide * (t < 0.18 ? 0.72 + t * 1.5 : 1 - pow((t - 0.18) / 0.82, 1.25) * 0.86), cx = X + lean * t * t
            for i in Int(-w - 1)...Int(w + 1) where abs(Double(i)) <= w + (noise((i + 60) / 2, j / 2, seed) - 0.55) * 1.5 {
                let v = -Double(i) / max(1, w) * 0.35 + t * 0.7 - 0.35 + (noise((i + 60) / 2, (j + seed) / 2, seed + 1) - 0.5) * 1.3 + (noise(i, j, seed + 2) - 0.5) * 0.4
                a.dot(cx + Double(i), Y + Double(j), purple[tone][v > 0.42 ? 3 : v > 0.02 ? 2 : v > -0.45 ? 1 : 0])
            }
        }
        if full { for q in 0..<3 { a.dot(X + (noise(q, seed, 7) - 0.5) * wide * 1.3, Y + high * (0.12 + noise(q, seed, 8) * 0.45), 0xffe08a) } }
        let tip = Double(Int(high)), at = tip / high
        a.dot(X + lean * at * at, Y + tip + 1, purple[tone][2])
        a.dot(X + lean * at * at, Y + tip + 2, 0x8fbf6a)
    }
    boughs(a, [(0, 16), (-6, 25), (-9, 33)], 2.4, 1, dim, k)
    boughs(a, [(1, 17), (6, 26), (8, 35)], 2.4, 1, dim, k)
    for (i, q) in [(-19.0, 22.0), (-11, 26), (-3, 29), (5, 29), (13, 26), (20, 22), (-15, 33), (-6, 37), (3, 38), (11, 34), (17, 31)].enumerated() { leaves(q.0, q.1, 0, i + 5, 6.6) }
    if full {
        for (i, q) in [(-13.0, 33.0, 9.0, 3.4, -2.0), (-4, 39, 9, 3.2, -1), (6, 39, 9, 3.2, 1), (14, 33, 9, 3.4, 2), (-22, 25, 8, 3, -2.5), (23, 24, 8, 3, 2.5)].enumerated() { spray(q.0, q.1, q.2, q.3, q.4, 0, i * 7 + 11) }
    }
    for x in [-4.0, 5] { a.limb((m + x * k, s), (m, s + 5 * k), 2.2 * k, 2.4 * k, bark) }
    boughs(a, [(0, 0), (-1, 7), (0.5, 14), (-1, 22), (0, 32)], 4.8, 1.4, bark, k)
    boughs(a, [(0, 12), (-7, 17), (-14, 20), (-20, 24)], 2.8, 1, bark, k)
    boughs(a, [(0, 13), (7, 18), (14, 20), (20, 23)], 2.8, 1, bark, k)
    boughs(a, [(-1, 21), (-6, 27), (-10, 32)], 2, 1, bark, k)
    boughs(a, [(0, 20), (6, 26), (11, 31)], 2, 1, bark, k)
    for (i, q) in [(-21.0, 21.0), (-13, 20), (-6, 25), (2, 26), (9, 22), (16, 20), (22, 20), (-17, 28), (-9, 31), (0, 34), (9, 31), (17, 28)].enumerated() { leaves(q.0, q.1, i % 3 == 0 ? 2 : 1, i + 35, 6) }
    if g >= 0.65 {
        for (i, q) in [
            (-19.0, 29.0, 10.0, 3.6, -2.0), (-9.5, 34, 11, 3.8, -1.4), (0, 37, 11.5, 4, 0), (9.5, 34, 11, 3.8, 1.4), (18.5, 29, 10, 3.6, 2), (-24, 20, 8.5, 3.1, -2.2),
            (24.5, 19, 8.5, 3.1, 2.2), (-13, 23, 9, 3.4, -1), (13.5, 22.5, 9, 3.4, 1), (-4.5, 27, 9.5, 3.4, -0.6), (5, 26, 9.5, 3.4, 0.8),
        ].enumerated() { spray(q.0, q.1, q.2, q.3, q.4, i % 3 == 1 ? 1 : 2, i * 7 + 101) }
    }
    for (x, y, d) in [(-9.0, 21.0, 200.0), (4, 23, 160), (18, 18, 150), (-19, 18, 210), (9, 19, 190)] {
        a.petal(m + x * k, s + y * k, d, 5 * (0.45 + 0.55 * k), 1.6, [leaf[2][1], leaf[2][1], leaf[2][2], leaf[2][0]])
    }
    if g >= 1 {
        for (n, x) in [-20, -15, 14, 19, 24].enumerated() {
            a.set(mid + x, 0, purple[2][n % 2 + 1])
            a.set(mid + x + 1, 0, purple[2][2])
        }
    }
    return a
}

/// Shonalu: long chains of yellow flowers that hang from every branch.
private func goldenShower(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid)
    a.pot(12, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), leaf: [[C]] = [[0x2c5a2c, 0x3c7434, 0x52903e], [0x3f8036, 0x5fa446, 0x92cc62]]
    if g < 0.2 {
        sapling(a, 0.5 + g * 3, leaf[1])
        return a
    }
    let k = grownSize(g), full = g >= 0.95, bark: [C] = [0x4b3b30, 0x75604f, 0x9c846e], dim: [C] = [0x342921, 0x4d3e33, 0x655245]
    let gold: [[C]] = [[0x8a5c06, 0xb07c0e, 0xcf9a1c, 0xe3b63a], [0xb27a08, 0xe0a714, 0xf8cb2a, 0xffe05c], [0xc88f0c, 0xf5c122, 0xffdf4a, 0xfff3a2]]
    func leaves(_ at: [(Double, Double)], _ tone: Int, _ seed: Int, _ len: Double) {
        for (i, q) in at.enumerated() {
            fan(a, m + q.0 * k, s + q.1 * k, from: -125, step: 50, 6, len * (0.45 + 0.55 * k), 1.8, 30, [leaf[tone][0], leaf[tone][1], leaf[tone][2], leaf[tone][0]], i + seed)
        }
    }
    // Loose, with gaps to see through, and round green buds at the end.
    func chain(_ x: Double, _ y: Double, _ long: Double, _ tone: Int, _ seed: Int) {
        let len = full ? long : long * 0.42, X = m + x * k, Y = s + y * k
        func sway(_ i: Int) -> Double { sin(Double(i) * 0.38 + x) * 0.6 }
        for i in 0...Int(len) {
            let t = Double(i) / len, w = (full ? 2.2 : 1.5) * min(1, 0.6 + t * 3) * (1 - pow(t, 2.2) * 0.8)
            for j in -3...3 where abs(Double(j)) <= w + (noise(j + 40, i, seed) - 0.55) * 1.3 {
                let v = -Double(j) / 3 * 0.45 - t * 0.35 + 0.2 + (noise((j + 41) / 2, (i + seed) / 2, seed + 1) - 0.5) * 1.5
                a.dot(X + sway(i) + Double(j), Y - Double(i), gold[tone][v > 0.45 ? 3 : v > -0.05 ? 2 : v > -0.5 ? 1 : 0])
            }
        }
        for n in 1...(full ? 2 : 3) { a.dot(X + sway(Int(len) + n), Y - len - Double(n), n == 1 ? 0xa9c04a : 0x8fae3e) }
    }
    boughs(a, [(0, 18), (-7, 28), (-12, 37)], 2.4, 1, dim, k)
    boughs(a, [(1, 19), (8, 29), (12, 38)], 2.4, 1, dim, k)
    leaves([(-20, 32), (-13, 38), (-5, 42), (4, 43), (12, 40), (19, 34), (-9, 32), (8, 33)], 0, 5, 6)
    if full {
        for (i, q) in [(-22.0, 31.0, 12.0), (-17, 35, 15), (-12, 38, 17), (-7, 40, 14), (-2, 41, 16), (3, 41, 14), (8, 40, 17), (13, 37, 15), (18, 34, 15), (22, 31, 12)].enumerated() { chain(q.0, q.1, q.2, 0, i * 7 + 11) }
    }
    for x in [-4.0, 5] { a.limb((m + x * k, s), (m, s + 5 * k), 2.2 * k, 2.4 * k, bark) }
    boughs(a, [(0, 0), (1, 8), (-0.5, 16), (0.5, 25), (-0.5, 36), (0, 42)], 5, 1.3, bark, k)
    boughs(a, [(0, 15), (-8, 23), (-16, 28), (-24, 30)], 2.9, 1, bark, k)
    boughs(a, [(0, 17), (8, 24), (17, 29), (24, 29)], 2.9, 1, bark, k)
    boughs(a, [(0, 25), (-7, 33), (-14, 38)], 2.1, 1, bark, k)
    boughs(a, [(0, 27), (7, 35), (14, 39)], 2.1, 1, bark, k)
    leaves([(-22, 32), (-15, 37), (-7, 43), (1, 46), (9, 43), (16, 37), (22, 31)], 1, 35, 5.4)
    if !full { leaves([(-17, 31), (-10, 36), (-3, 39), (5, 39), (12, 36), (18, 31)], 1, 55, 5.4) }
    if g >= 0.65 {
        for (i, q) in [
            (-24.0, 29.0, 13.0), (-20, 33, 19), (-15.5, 37, 14), (-11.5, 40, 20), (-7, 43, 13), (-3, 44, 17), (1.5, 45.5, 12), (6, 44, 18), (10.5, 41.5, 13), (15, 38, 20), (19, 34, 14),
            (23.5, 30, 17), (26, 26, 8), (-26.5, 26, 7),
        ].enumerated() { chain(q.0, q.1 - (full ? 0 : 6), q.2, i % 2 == 0 ? 1 : 2, i * 7 + 101) }
    }
    // a few leaves over the tops of the chains
    leaves([(-21, 33.5), (-9.5, 43), (3.5, 47), (13, 41.5), (22, 32.5)], 1, 75, 4)
    if g >= 1 {
        for (n, x) in [-24, -19, -16, 15, 20, 25].enumerated() {
            a.set(mid + x, 0, gold[2][n % 2 + 1])
            a.set(mid + x + 1, 0, gold[2][1])
        }
    }
    return a
}

/// Kodom: golden balls full of pale pins, each in its own whorl of broad leaves.
private func kadam(_ g: Double) -> Grid {
    let a = Grid(), m = Double(mid)
    a.pot(12, 8)
    if g < 0.1 {
        bump(a)
        return a
    }
    let s = Double(a.soil), far: [C] = [0x1d4526, 0x27592d, 0x336d36], middle: [C] = [0x2b6a2f, 0x3f8b3b, 0x5ca848], near: [C] = [0x2f6f30, 0x4f9c40, 0x86c65c]
    if g < 0.2 {
        sapling(a, 0.5 + g * 3, near)
        return a
    }
    let k = grownSize(g), full = g >= 0.95, bark: [C] = [0x3d2c22, 0x5f4736, 0x84674f], dim: [C] = [0x2d221b, 0x453429, 0x594537]
    func whorl(_ x: Double, _ y: Double, _ len0: Double, _ c: [C], _ seed: Int) {
        for q in [3, 2, 4, 1, 5, 0] {
            let d = Double(q) * 60 + 30 + (noise(q, seed) - 0.5) * 30, r = d * .pi / 180, len = len0 * (0.45 + 0.55 * k) * (0.88 + noise(q, seed, 2) * 0.26), X = m + x * k, Y = s + y * k
            // a dark edge and a light rib
            a.petal(X, Y, d, len, 2.7 * (0.5 + 0.5 * k), [c[1], c[1], c[1], c[0]], 0.95)
            for n in stride(from: 3, to: Int(len), by: 1) { a.dot(X + sin(r) * Double(n), Y + cos(r) * Double(n) * 0.95, c[2]) }
        }
    }
    func ball(_ x: Double, _ y: Double, _ r: Double, _ tone: Int) {
        let gold: [C] = [[0x7f4d12, 0xa8701f, 0xc99136, 0xdcb468], [0xb5690c, 0xe39a1e, 0xffc540, 0xfff3cf], [0x5f8a2c, 0x8fb23c, 0xc3c94e, 0xe9e59a]][tone]
        let X = (m + x * k).rounded(), Y = (s + y * k).rounded(), R = Int(r + 2)
        for j in -R...R {
            for i in -R...R {
                let d = hypot(Double(i), Double(j)), v = Double(j) * 0.7 - Double(i) * 0.5
                if d <= r {
                    let pin = (i + 40) % 2 == 0 && (j + 40) % 2 == 0
                    a.dot(X + Double(i), Y + Double(j), pin ? (v > -r * 0.3 ? gold[3] : gold[2]) : v > r * 0.1 ? gold[2] : v > -r * 0.55 ? gold[1] : gold[0])
                } else if d <= r + 1.3 {
                    a.dot(X + Double(i), Y + Double(j), (i + j + 40) % 2 == 0 ? (v > -r * 0.7 ? gold[3] : gold[2]) : gold[v > 0 ? 1 : 0])
                }
            }
        }
    }
    boughs(a, [(0, 18), (-5, 28), (-9, 36)], 2.4, 1, dim, k)
    boughs(a, [(1, 20), (7, 30), (8, 38)], 2.4, 1, dim, k)
    for (i, q) in [(-17.0, 26.0), (-7, 23), (-14, 38), (-3, 33), (7, 24), (17, 28), (5, 36), (13, 41), (-2, 43)].enumerated() { whorl(q.0, q.1, 7, far, i + 3) }
    if full { for (x, y) in [(-15.0, 27.0), (11, 28), (-5, 38)] { ball(x, y, 1.8, 0) } }
    for x in [-5.0, 5] { a.limb((m + x * k, s), (m, s + 5 * k), 2.4 * k, 2.6 * k, bark) }
    boughs(a, [(0, 0), (0.5, 8), (-0.5, 16), (1, 24), (0, 33), (1, 40)], 5, 1.3, bark, k)
    boughs(a, [(0, 11), (-7, 15), (-14, 17), (-21, 21)], 2.8, 1, bark, k)
    boughs(a, [(0, 13), (8, 17), (15, 18), (21, 22)], 2.8, 1, bark, k)
    boughs(a, [(0.5, 20), (-7, 25), (-13, 31)], 2.2, 1, bark, k)
    boughs(a, [(0.5, 23), (8, 28), (14, 34)], 2.2, 1, bark, k)
    let ends = [(-21.0, 21.0), (-12, 15.5), (21, 22), (13, 15.5), (-19, 32), (19, 33), (-5, 24.5), (5.5, 20.5), (-11, 40), (10.5, 41), (6, 31), (-4, 33), (0, 42)]
    for (i, q) in ends.enumerated() { whorl(q.0, q.1, 8.2, i % 3 == 0 ? middle : near, i + 33) }
    if g >= 0.65 {
        for (i, q) in ends.enumerated() where i != 11 {
            if full { ball(q.0, q.1 + 1, i % 4 == 3 ? 2 : 2.5, 1) } else { ball(q.0, q.1 + 1, 0.9, 2) }
        }
    }
    return a
}
