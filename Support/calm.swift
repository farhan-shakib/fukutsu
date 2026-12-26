// Draws the small calm movements that the Pet Cats Pack doesn't have, from each cat's own pictures.
// Run from the project folder:
//   swiftc Support/calm.swift -o build/calm && build/calm
// Calm.png is 15 frames of 50 x 50, like the pack's:
//   0-3 sitting, the tail lifted more and more; 4-7 the same lying down; 8 eyes half shut; 9 shut;
//   10 both front paws down; 11-12 the near one lifted; 13-14 the far one lifted
import AppKit

/// The part of a frame that a cat draws in: rows 15 to 31, columns 10 to 39.
typealias Pixels = [[UInt32?]]
let left = 10, top = 15, wide = 30, high = 17

struct Look {
    var lid: UInt32
    /// The columns and row of the eyes, seen from the front and from the side.
    var front: [Int], frontRow: Int, side: [Int], sideRow: Int
    /// The columns of the near front leg.
    var near: ClosedRange<Int>
    /// The seventh cat's eyes are two wide, with a lid above them.
    var smug = false
}
let looks = [
    Look(lid: 0x5f4710, front: [16, 18], frontRow: 19, side: [23], sideRow: 21, near: 21...22),
    Look(lid: 0x121515, front: [16, 18], frontRow: 19, side: [23], sideRow: 21, near: 21...22),
    Look(lid: 0x342d2b, front: [16, 18], frontRow: 19, side: [23], sideRow: 21, near: 21...22),
    Look(lid: 0x3e3c3c, front: [17, 19], frontRow: 20, side: [23], sideRow: 20, near: 21...22),
    Look(lid: 0x5c5c5c, front: [17, 19], frontRow: 19, side: [20, 22], sideRow: 22, near: 20...22),
    Look(lid: 0x3c3c3c, front: [16, 18], frontRow: 19, side: [23], sideRow: 21, near: 21...22),
    Look(lid: 0x4a3f2c, front: [15, 18], frontRow: 20, side: [22], sideRow: 21, near: 21...22, smug: true),
    Look(lid: 0x6b3d18, front: [16, 18], frontRow: 19, side: [23], sideRow: 21, near: 21...22),
    Look(lid: 0x7d5a30, front: [16, 18], frontRow: 19, side: [23], sideRow: 21, near: 21...22),
]

func load(_ path: String, _ frame: Int) -> Pixels {
    let r = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: path)))!
    return (0..<high).map { y in
        (0..<wide).map { x in
            // The numbers as they are in the file. A converted color would make the fur flash.
            var p = [Int](repeating: 255, count: 4)
            r.getPixel(&p, atX: frame * 50 + left + x, y: top + y)
            return p[3] < 128 ? nil : UInt32(p[0]) << 16 | UInt32(p[1]) << 8 | UInt32(p[2])
        }
    }
}

func mix(_ a: UInt32, _ b: UInt32) -> UInt32 {
    var out: UInt32 = 0
    for s in [16, 8, 0] as [UInt32] { out |= ((((a >> s) & 255) + ((b >> s) & 255)) / 2) << s }
    return out
}

/// Lifts the tip of the tail. Lying down the tail is out of sight, so it slides out first, in the color given.
func tail(_ p: Pixels, _ up: Int, lying: UInt32? = nil) -> Pixels {
    let lyingTail = [[], [(8, 0), (7, 0)], [(8, 0), (7, 0), (6, 1)], [(8, 0), (7, 1), (6, 2), (6, 3)]]
    let sittingTail = [[], [(8, 1)], [(8, 1), (8, 2), (7, 3)], [(8, 1), (7, 2), (7, 3), (6, 4)]]
    var out = p
    let floor = high - 1, color = lying ?? p[floor][8]
    if lying == nil, up > 0 { out[floor][8] = nil }
    for (x, y) in (lying == nil ? sittingTail : lyingTail)[up] { out[floor - y][x] = color }
    return out
}

/// The outer end of a shut eye is only half as dark, so that the two don't join up.
func eyes(_ p: Pixels, _ look: Look, shut: Bool, side: Bool) -> Pixels {
    var out = p
    let row = (side ? look.sideRow : look.frontRow) - top
    if look.smug {
        // Half shut, the pupils fade. Shut, the lids come all the way down.
        for x in side ? look.side : look.front {
            for n in 0...1 {
                out[row][x + n] = shut ? look.lid : mix(look.lid, 0xede7dc)
                if shut { out[row - 1][x + n] = side ? 0xdd9440 : 0xede7dc }
            }
        }
        return out
    }
    for (i, x) in (side ? look.side : look.front).enumerated() {
        guard shut else { out[row][x] = mix(p[row][x]!, look.lid); continue }
        let end = x + (i == 0 ? -1 : 1), fur = p[row][end]!
        out[row][x] = mix(look.lid, mix(look.lid, fur))
        out[row][end] = mix(fur, mix(look.lid, fur))
    }
    return out
}

/// One front paw lifted by one or two pixels. The head sinks a little into each press.
func knead(_ p: Pixels, _ look: Look, _ paw: ClosedRange<Int>, _ lift: Int) -> Pixels {
    var out = eyes(p, look, shut: true, side: true)
    guard lift > 0 else { return out }
    for x in paw { for y in 15...16 { out[y][x] = nil } }
    for x in paw {
        if lift == 1 {
            out[15][x] = p[16][x]
        } else {
            out[13][x] = p[14][x]
            out[14][x] = p[14][x]
        }
    }
    if lift == 2 {
        for x in paw { out[14][x + 1] = p[16][x] }
        for y in stride(from: 9, through: 1, by: -1) { for x in 17..<wide { out[y][x] = out[y - 1][x] } }
    }
    return out
}

for (n, look) in looks.enumerated() {
    let folder = "Support/Cat/\(n + 1)/"
    let sit = load(folder + "Sit.png", 0), side = load(folder + "LieDown.png", 4), rest = load(folder + "Rest.png", 0)
    let frames = (0...3).map { tail(sit, $0) } + (0...3).map { tail(rest, $0, lying: side[16][8]) }
        + [eyes(sit, look, shut: false, side: false), eyes(sit, look, shut: true, side: false)]
        + [knead(side, look, look.near, 0), knead(side, look, look.near, 1), knead(side, look, look.near, 2), knead(side, look, 18...19, 1), knead(side, look, 18...19, 2)]
    let c = CGContext(data: nil, width: frames.count * 50, height: 50, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for (i, frame) in frames.enumerated() {
        for (y, row) in frame.enumerated() {
            for (x, v) in row.enumerated() {
                guard let v else { continue }
                c.setFillColor(CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1))
                c.fill(CGRect(x: i * 50 + left + x, y: 49 - top - y, width: 1, height: 1))
            }
        }
    }
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "Calm.png"))
}
