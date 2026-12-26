// Paints the two cubs over the cats' movements: a Bengal tiger over the gray tabby, whose stripes follow
// his body, and a lion over the ginger one. Every outline is the cat's own; only colors change.
// Run from the project folder, before hang.swift, calm.swift and slip.swift:
//   swiftc Support/cubs.swift -o build/cubs && build/cubs
import AppKit

typealias Pixels = [[UInt32?]]
let clips = ["Idle", "Itch", "LickLeg", "LickPaw", "LieDown", "Meow", "Rest", "Run", "Sit", "Sleep", "Stretch", "Walk"]

/// The numbers as they are in the file. A converted color would make the fur flash.
func load(_ cat: Int, _ clip: String) -> [Pixels] {
    let r = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: "Support/Cat/\(cat)/\(clip).png")))!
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

struct Cub {
    var number: Int, base: Int
    /// The cat's colors, as the cub's fur in the same light.
    var fur: [UInt32: UInt32]
    var key: [Character: UInt32]
    /// The face from the front, from the ears down, and from the side, around the eye.
    var front: [String], side: [String]
    var ear: Character, tail: UInt32, spots = false
}
let tiger = Cub(
    number: 8, base: 6,
    fur: [0xa8a9a9: 0xec8f2e, 0xa0a0a0: 0xd97c22, 0xc0c0c0: 0xf6e3c6, 0xd6d6d6: 0xfdf3e2, 0x848484: 0xc4691a, 0x4f4f4f: 0x2c221d, 0x646464: 0x99541a,
          0x65391b: 0xdb7f78, 0xe8d82a: 0x1f1713],
    key: ["K": 0x2c221d, "O": 0xec8f2e, "W": 0xfdf3e2, "P": 0xdb7f78, "E": 0x1f1713],
    front: ["K...K", "KOKOK", "OWKWO", "OEOEO", "WWOWW", "WWPWW", "KWWWK"],
    side: ["..K...", ".KOK..", "KOOWO.", "OKOEO.", "OOWWP.", ".KWWW."], ear: "K", tail: 0x2c221d)
let lion = Cub(
    number: 9, base: 1,
    fur: [0x9b7521: 0xe0b26e, 0x95701f: 0xd6a660, 0x8f6c1f: 0xcf9d58, 0x88671c: 0xc8954f, 0x88671d: 0xc8954f, 0x7e5e18: 0xb58342, 0x785b18: 0xb98846,
          0x6b5012: 0x966a34, 0xb59858: 0xf5e2bd, 0xd6c295: 0xf8ead0, 0xb48827: 0xe8bf7f, 0xa1781e: 0xe0b26e, 0x505121: 0x1f1713, 0xac7a0a: 0xa8584c],
    key: ["b": 0x9a6b3a, "S": 0xe0b26e, "s": 0xc8954f, "W": 0xfbf0da, "B": 0xa8584c, "E": 0x1f1713],
    front: ["b...b", "bSsSb", "SWSWS", "SESES", "WWSWW", "WWBWW", "sWWWs"],
    side: ["..b...", ".bSS..", "SSSWS.", "SSSES.", "SSWWB.", ".SWWW."], ear: "b", tail: 0x5f3d22, spots: true)

/// `ginger` is the first cat in the same moment: his ears and eyes have colors of their own, which tell where they are.
func paint(_ k: Cub, _ clip: String, _ f: Int, _ source: Pixels, _ ginger: Pixels) -> Pixels {
    var out = source.map { $0.map { $0.map { k.fur[$0] ?? $0 } } }
    func find(_ c: UInt32) -> [(x: Int, y: Int)] { (0..<50).flatMap { y in (0..<50).compactMap { x in ginger[y][x] == c ? (x: x, y: y) : nil } } }
    func over(_ rows: [String], _ x: Int, _ y: Int) {
        for (j, r) in rows.enumerated() { for (i, c) in r.enumerated() where c != "." && out[y + j][x + i] != nil { out[y + j][x + i] = k.key[c] } }
    }
    let ears = find(0xd6c295), front = ["Sit", "LickPaw", "LickLeg", "Itch"].contains(clip)
    // LickLeg lifts a paw higher than the head.
    let ear = clip == "LickLeg" ? ears.first { $0.x == (f == 2 || f == 3 ? 25 : 24) }! : ears[0]

    // The dark end of the tail. Resting, it is out of sight.
    if clip != "Rest", let x = (0..<50).first(where: { x in (0..<50).contains { out[$0][x] != nil } }), let y = (0..<50).first(where: { out[$0][x] != nil }) {
        for n in 0...1 where out[y][x + n] != nil { out[y][x + n] = k.tail }
    }
    if k.spots, !front {
        let rump = (0..<50).first { x in (0..<50).filter { out[$0][x] != nil }.count >= 3 } ?? 0
        for x in rump..<max(rump + 1, ears[0].x - 3) {
            guard let y0 = (0..<50).first(where: { out[$0][x] != nil }) else { continue }
            let d = (x - rump) % 4
            guard d == 1 || d == 3, y0 + d < 31 else { continue }
            if out[y0 + d][x] == 0xe0b26e { out[y0 + d][x] = 0xc08a48 } else if out[y0 + d][x] == 0xc8954f { out[y0 + d][x] = 0xa87838 }
        }
    }
    switch clip {
    case "Sit": over(k.front, ear.x, ear.y)
    // The tongue and the paw are left as they are.
    case "LickPaw", "LickLeg": over(Array(k.front.prefix(f == 0 || f == 4 ? 7 : 4)), ear.x, ear.y)
    case "Itch": over(Array(k.front.prefix(2)), ear.x, ear.y)
    case "Sleep": over(["\(k.ear)...\(k.ear)"], ear.x, ear.y)
    default:
        let eye = find(0x505121).first ?? (x: ear.x + 1, y: ear.y + 3)
        // Meowing, the mouth is open.
        over(Array(k.side.prefix(clip == "Meow" && f > 0 ? 4 : 6)), eye.x - 3, eye.y - 3)
    }
    return out
}

for k in [tiger, lion] {
    let folder = "Support/Cat/\(k.number)/"
    try! FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    for clip in clips {
        let ginger = load(1, clip), source = load(k.base, clip)
        precondition(ginger.count == source.count, "\(clip) has \(source.count) frames, not \(ginger.count)")
        let c = CGContext(data: nil, width: source.count * 50, height: 50, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for f in source.indices {
            for (y, row) in paint(k, clip, f, source[f], ginger[f]).enumerated() { for (x, v) in row.enumerated() {
                guard let v else { continue }
                c.setFillColor(CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1))
                c.fill(CGRect(x: f * 50 + x, y: 49 - y, width: 1, height: 1))
            } }
        }
        try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + clip + ".png"))
    }
}
