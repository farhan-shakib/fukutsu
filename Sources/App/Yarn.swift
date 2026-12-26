import AppKit

/// The cat's ball of yarn. It lies at his paws in a small window of its own, and rolls a pixel or two when he pats it.
/// Clicks go through it.
@MainActor
final class Yarn {
    private static let scale: CGFloat = 3, across = 9, wide = 23
    private static let size = CGSize(width: CGFloat(wide) * scale, height: CGFloat(across) * scale)
    /// How far it can roll, and the pictures for that.
    private static let reach = 2
    private static let pictures = (0...reach).compactMap { picture($0) }
    /// Once around, for when it rolls away.
    private static let turns = (0..<8).compactMap { picture(1, turned: Double($0) * .pi / 4) }
    /// From the middle of the cat to the near side of the ball.
    private static let gap: CGFloat = 8 * scale

    private var panel: NSPanel?
    private let view = PixelView(size: size, label: "A ball of yarn")
    private var flipped = false
    private var rolled: CGFloat = 0

    /// In front of the cat standing at `spot`.
    func show(at spot: CGPoint, left: Bool, level: NSWindow.Level) {
        let p = panel ?? .floating(view)
        panel = p
        (flipped, rolled) = (left, 0)
        p.ignoresMouseEvents = true
        p.level = level
        p.setFrameOrigin(NSPoint(x: left ? spot.x - Self.gap - Self.size.width : spot.x + Self.gap, y: spot.y))
        roll(0)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.3; p.animator().alphaValue = 1 }
    }

    /// This many pixels away from the cat.
    func roll(_ by: Int) {
        guard panel != nil, Self.pictures.indices.contains(by) else { return }
        view.show(Self.pictures[by], flipped: flipped)
    }

    /// Rolls along the floor by itself, as far as the screen goes.
    func slide(_ by: CGFloat, within f: NSRect) {
        guard let p = panel else { return }
        let x = min(f.maxX - Self.size.width, max(f.minX, p.frame.minX + by))
        rolled += x - p.frame.minX
        p.setFrameOrigin(NSPoint(x: x, y: p.frame.minY))
        let around = CGFloat(Self.across) * Self.scale * .pi, n = Int((rolled / around * 8).rounded(.down)) * (flipped ? -1 : 1)
        view.show(Self.turns[((n % 8) + 8) % 8], flipped: flipped)
    }

    /// Fades away.
    func hide() {
        guard let p = panel else { return }
        panel = nil
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.4; p.animator().alphaValue = 0 }, completionHandler: { p.orderOut(nil) })
    }

    /// Strands wound two ways around the ball, and a loose end on the floor that shortens as it rolls.
    private static func picture(_ by: Int, turned: Double? = nil) -> CGImage? {
        guard let c = CGContext(data: nil, width: wide, height: across, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        func set(_ x: Int, _ y: Int, _ color: UInt32) {
            c.setFillColor(PixelGrid.color(color))
            c.fill(CGRect(x: x, y: y, width: 1, height: 1))
        }
        for x in by + 5..<wide { set(x, [0, 0, 0, 1, 1, 0, 0, 1][x % 8], x % 3 == 0 ? 0x9c1830 : 0xc92f4b) }
        let m = Double(across - 1) / 2, angle = turned ?? Double(by) / m
        for y in 0..<across {
            for x in 0..<across {
                let dx = Double(x) - m, dy = Double(y) - m
                guard hypot(dx, dy) < m + 0.35 else { continue }
                let u = dx * cos(angle) - dy * sin(angle), v = dx * sin(angle) + dy * cos(angle)
                let strand = Int(((u + v * 0.4 > 0.4 ? v - u * 0.45 : u * 0.9 + v * 0.7) + 20).rounded(.down)) % 3
                let low = dy - dx * 0.4 < -2.2
                set(by + x, y, low ? [0x7d1226, 0x9c1830, 0xb3223c][strand] : [0xb3223c, 0xdb4560, 0xf08a9b][strand])
            }
        }
        return c.makeImage()
    }
}
