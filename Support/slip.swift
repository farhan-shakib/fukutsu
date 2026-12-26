// Draws the cat losing his footing on a slope, from each cat's own running pictures.
// Run from the project folder:
//   swiftc Support/slip.swift -o build/slip && build/slip
// Slip.png is 2 frames of 50 x 50, like the pack's, for a cat that faces right, up the slope:
//   0 flat on his belly, reaching out to hold on; 1 stretched out long as he slides down backward
import AppKit

/// The part of a frame that a cat draws in: rows 15 to 31, columns 10 to 39.
let left = 10, top = 15, wide = 30, high = 17
typealias Pixels = [[UInt32?]]

/// Only the cat, without the empty space around him.
func load(_ path: String, _ frame: Int) -> Pixels {
    let r = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: path)))!
    let all: Pixels = (0..<50).map { y in
        (0..<50).map { x in
            // The numbers as they are in the file. A converted color would make the fur flash.
            var p = [Int](repeating: 255, count: 4)
            r.getPixel(&p, atX: frame * 50 + x, y: y)
            return p[3] < 128 ? nil : UInt32(p[0]) << 16 | UInt32(p[1]) << 8 | UInt32(p[2])
        }
    }
    let ys = (0..<50).filter { y in all[y].contains { $0 != nil } }, xs = (0..<50).filter { x in all.contains { $0[x] != nil } }
    return ys.map { y in xs.map { all[y][$0] } }
}

for cat in 1...9 {
    let folder = "Support/Cat/\(cat)/"
    // Without the lowest rows, his legs, he lies on the floor.
    let frames: [Pixels] = [load(folder + "Run.png", 4).dropLast(3), load(folder + "Run.png", 3).dropLast(2)]
    let c = CGContext(data: nil, width: frames.count * 50, height: 50, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for (i, frame) in frames.enumerated() {
        precondition(frame.count <= high && frame[0].count <= wide, "cat \(cat), frame \(i) is \(frame[0].count) x \(frame.count)")
        // In the middle, with the lowest pixel on the floor.
        let x0 = i * 50 + left + (wide - frame[0].count) / 2
        for (y, row) in frame.reversed().enumerated() {
            for (x, v) in row.enumerated() {
                guard let v else { continue }
                c.setFillColor(CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1))
                c.fill(CGRect(x: x0 + x, y: 50 - top - high + y, width: 1, height: 1))
            }
        }
    }
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "Slip.png"))
}
