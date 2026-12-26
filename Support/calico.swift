// Paints the seventh cat, white with orange and gray patches, over the movements of the first.
// Its outline is the first cat's; the third one's colors tell the back and the tail from the legs.
// Run from the project folder, before hang.swift and calm.swift:
//   swiftc Support/calico.swift -o build/calico && build/calico
import AppKit

typealias Pixels = [[UInt32?]]
let clips = ["Idle", "Itch", "LickLeg", "LickPaw", "LieDown", "Meow", "Rest", "Run", "Sit", "Sleep", "Stretch", "Walk"]

/// The numbers as they are in the file. A converted color would make the fur flash.
func load(_ cat: Int, _ clip: String) -> [Pixels]? {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: "Support/Cat/\(cat)/\(clip).png")), let r = NSBitmapImageRep(data: data) else { return nil }
    return (0..<r.pixelsWide / 50).map { f in
        (0..<50).map { y in
            (0..<50).map { x in
                var p = [Int](repeating: 255, count: 4)
                r.getPixel(&p, atX: f * 50 + x, y: y)
                return p[3] < 128 ? nil : UInt32(p[0]) << 16 | UInt32(p[1]) << 8 | UInt32(p[2])
            }
        }
    }
}

/// The ginger cat's colors, as white fur in the same light.
let white: [UInt32: UInt32] = [
    0x9b7521: 0xe4ddd1, 0x95701f: 0xd9d1c4, 0x8f6c1f: 0xc9c0b2, 0x88671c: 0xc6bdaf, 0x88671d: 0xc6bdaf, 0x7e5e18: 0xb0a698, 0x785b18: 0xaba193, 0x6b5012: 0x958c80,
    0xb59858: 0xede7dc, 0xd6c295: 0xe9e2d5, 0xb48827: 0xede7dc, 0xa1781e: 0xe4ddd1, 0x505121: 0x3d3a2a, 0xac7a0a: 0xd98d86, 0xa83e3e: 0xc4565a,
]
let plain: Set<UInt32> = [0x505121, 0xac7a0a, 0xa83e3e]
enum Patch { case orange, gray }
func color(_ patch: Patch, over c: UInt32) -> UInt32 {
    let light = [0x9b7521, 0xb59858, 0xd6c295, 0x95701f, 0xb48827].contains(c)
    switch patch {
    case .orange: return light ? 0xdd9440 : 0xc27c30
    case .gray: return light ? 0x87838a : 0x6e6a72
    }
}

func paint(_ clip: String, _ f: Int, _ p: Pixels, _ siamese: Pixels?) -> Pixels {
    var patch: [[Patch?]] = Array(repeating: Array(repeating: nil, count: 50), count: 50)
    func put(_ x: Int, _ y: Int, _ c: Patch) { if 0..<50 ~= x, 0..<50 ~= y { patch[y][x] = c } }
    let ears = (0..<50).flatMap { y in (0..<50).compactMap { x in p[y][x] == 0xd6c295 ? (x: x, y: y) : nil } }
    let front = ["Sit", "LickPaw", "LickLeg", "Itch"].contains(clip)
    // LickLeg lifts a paw higher than the head.
    let ear = clip == "LickLeg" ? ears.first { $0.x == (f == 2 || f == 3 ? 25 : 24) }! : ears[0]
    if front {
        // One ear and brow in each color, and white between them.
        for y in 0...2 { for x in 0...1 { put(ear.x + x, ear.y + y, .orange) }; for x in 3...4 { put(ear.x + x, ear.y + y, .gray) } }
        put(ear.x, ear.y + 3, .orange); put(ear.x + 4, ear.y + 3, .gray)
        // The hip on one side, and the shoulder on the other.
        if clip == "LickLeg" {
            for y in 27...30 { for x in 29...31 + (y - 27) { put(x, y, .orange) } }
            for (x, y) in [(21, 28), (22, 28), (20, 29), (21, 29), (22, 29), (20, 30), (21, 30)] { put(x, y, .gray) }
        } else {
            for (y, x) in [(27, 23...24), (28, 22...24), (29, 21...24), (30, 21...23)] { x.forEach { put($0, y, .orange) } }
            for (y, x) in [(24, 29...30), (25, 29...30), (26, 29...30), (27, 30...30)] { x.forEach { put($0, y, .gray) } }
            for x in 17...20 { put(x, 31, .gray) }
        }
    } else if clip == "Sleep" {
        for (x, y) in [(32, 27), (32, 28), (33, 28), (31, 29), (32, 29)] { put(x, y, .orange) }
        for (x, y) in [(35, 27), (35, 28), (36, 29), (35, 29)] { put(x, y, .gray) }
    } else {
        // From the side: an orange ear and brow, and gray down the neck.
        let tip = clip == "Meow" && f > 0 ? ears.filter { $0.y <= ears[0].y + 1 }.map(\.x).max()! - 1 : ears[0].x
        let top = ears[0].y
        for y in top...top + 2 { for x in tip - 1...tip + (y == top + 2 ? 1 : 2) { put(x, y, .orange) } }
        for y in top + 2...top + 4 { for x in tip - 4...tip - 2 { put(x, y, .gray) } }
    }
    if let s = siamese, !front {
        // The back, from the rump to the neck, as deep as each patch goes.
        let back = (0..<50).filter { x in (0..<50).contains { s[$0][x] == 0xc2c2c2 || s[$0][x] == 0xd5d5d5 } }
        let neck = clip == "Sleep" ? 30 : ears[0].x - 2
        if let rump = back.first {
            let long = max(6, neck - rump)
            for x in rump..<neck {
                guard let y0 = (0..<50).first(where: { s[$0][x] != nil && s[$0][x] != 0x5d5b5b && p[$0][x] != nil }) else { continue }
                let t = Double(x - rump) / Double(long)
                let deep = t < 0.4 ? (t < 0.08 || t > 0.3 ? 2 : 4) : t > 0.62 ? (t < 0.72 ? 2 : 4) : 0
                for y in y0..<y0 + deep where s[y][x] == 0xc2c2c2 || s[y][x] == 0xd5d5d5 { put(x, y, t < 0.4 ? .orange : .gray) }
            }
        }
        for y in 0..<50 { for x in 0..<50 where s[y][x] == 0x5d5b5b { put(x, y, .gray) } }
        // The two cats' tails differ a little when running, so what is thin behind the rump is the tail too.
        if clip == "Run", let rump = back.first {
            for x in 0..<rump { let column = (0..<50).filter { p[$0][x] != nil }; if let y = column.first, column.count < 3 || y < 24 { put(x, y, .gray); put(x, y + 1, .gray) } }
        }
    }
    var out = p
    for y in 0..<50 { for x in 0..<50 {
        guard let c = p[y][x] else { continue }
        if let k = patch[y][x], !plain.contains(c) { out[y][x] = color(k, over: c) } else { out[y][x] = white[c] ?? c }
    } }
    return out
}

try! FileManager.default.createDirectory(atPath: "Support/Cat/7", withIntermediateDirectories: true)
for clip in clips {
    let ginger = load(1, clip)!, siamese = load(3, clip)
    let frames = ginger.enumerated().map { f, frame in paint(clip, f, frame, siamese.flatMap { f < $0.count ? $0[f] : nil }) }
    let c = CGContext(data: nil, width: frames.count * 50, height: 50, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for (i, frame) in frames.enumerated() { for (y, row) in frame.enumerated() { for (x, v) in row.enumerated() {
        guard let v else { continue }
        c.setFillColor(CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1))
        c.fill(CGRect(x: i * 50 + x, y: 49 - y, width: 1, height: 1))
    } } }
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "Support/Cat/7/\(clip).png"))
}
