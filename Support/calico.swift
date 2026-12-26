// Paints the seventh cat over the movements of the first: white, with orange and gray on the forehead
// and the back only, and a smug face.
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

/// Heavy lids, a glance to the side and a small crooked smile. Seen from the front, the head is a little wider for it.
func smug(_ out: inout Pixels, _ clip: String, _ f: Int, _ ear: (x: Int, y: Int), eye: (x: Int, y: Int)?) {
    let key: [Character: UInt32] = [
        "O": 0xdd9440, "Y": 0x87838a, "W": 0xede7dc, "w": 0xd9d1c4, "s": 0xc6bdaf, 
        "L": 0x4a433c, "E": 0xffffff, "K": 0x26221f, "N": 0xd98d86, "M": 0xc4716c,
    ]
    func draw(_ x: Int, _ y: Int, _ rows: [String]) {
        for (j, r) in rows.enumerated() { for (i, c) in r.enumerated() where c != " " { out[y + j][x + i] = key[c] } }
    }
    let brow = [" s   s ", "sW   Ws", "wOOOYYw", "wOOOYYw", "WLLWLLW", "WEKWEKW"]
    switch clip {
    case "Sit": draw(ear.x - 1, ear.y - 1, brow + ["wWWNWWw", "wWWWWMw", " sWMMs "])
    // The tongue and the paw are left as they are.
    case "LickPaw", "LickLeg": draw(ear.x - 1, ear.y - 1, brow + (f == 0 || f == 4 ? ["wWWNWWw", "wWWWWMw"] : ["w     w"]))
    case "Itch": draw(ear.x - 1, ear.y - 1, [" s   s ", " W   W ", " OOOYY ", " OOOYY "])
    default:
        if clip != "Sleep" { out[ear.y][ear.x] = key["s"] }
        guard let eye else { return }
        draw(eye.x - 1, eye.y - 1, ["LL", "EK"])
        if clip != "Meow" || f == 0, out[eye.y + 2][eye.x] != nil { out[eye.y + 2][eye.x] = key["M"] }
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
        // Turned to us, only the edge of the back shows.
        if clip == "Sit" || clip == "LickPaw" {
            for (y, wide) in [(24, 1), (25, 2), (26, 2), (27, 2), (28, 3), (29, 2)] {
                if let x = (0..<50).first(where: { p[y][$0] != nil }) { for n in 0..<wide { put(x + n, y, y < 26 ? .gray : .orange) } }
            }
        }
    } else if clip == "Sleep" {
        put(33, 28, .orange); put(34, 28, .gray)
    } else {
        // The forehead, between the ear and the eye.
        let tip = clip == "Meow" && f > 0 ? ears.filter { $0.y <= ears[0].y + 1 }.map(\.x).max()! - 1 : ears[0].x, top = ears[0].y
        for x in tip - 1...tip { put(x, top + 1, .orange) }
        put(tip + 1, top + 1, .gray); put(tip - 1, top + 2, .orange)
    }
    if let s = siamese, !front {
        // Along the back, from the rump to the neck.
        let back = (0..<50).filter { x in (0..<50).contains { s[$0][x] == 0xc2c2c2 || s[$0][x] == 0xd5d5d5 } }
        let neck = clip == "Sleep" ? 30 : ears[0].x - 2
        if let rump = back.first {
            let long = max(6, neck - rump)
            for x in rump..<neck {
                guard let y0 = (0..<50).first(where: { s[$0][x] != nil && s[$0][x] != 0x5d5b5b && p[$0][x] != nil }) else { continue }
                let t = Double(x - rump) / Double(long)
                // Lying down, there is less of it to see.
                let high = (y0..<50).filter { p[$0][x] != nil }.count
                let deep = high < 5 ? (t > 0.92 ? 0 : 2) : t > 0.92 ? 0 : t < 0.1 || t > 0.82 ? 2 : 4
                for y in y0..<y0 + deep where s[y][x] == 0xc2c2c2 || s[y][x] == 0xd5d5d5 { put(x, y, t < 0.55 ? .orange : .gray) }
            }
        }
    }
    var out = p
    for y in 0..<50 { for x in 0..<50 {
        guard let c = p[y][x] else { continue }
        if let k = patch[y][x], !plain.contains(c) { out[y][x] = color(k, over: c) } else { out[y][x] = white[c] ?? c }
    } }
    smug(&out, clip, f, ear, eye: (0..<50).flatMap { y in (0..<50).compactMap { x in p[y][x] == 0x505121 ? (x: x, y: y) : nil } }.first)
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
