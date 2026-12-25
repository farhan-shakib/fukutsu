import AppKit

/// A small picture above the cat's head: a heart that floats up and fades, or an exclamation mark that stays.
@MainActor
final class Sign {
    enum Kind { case heart, alert }

    private static let scale: CGFloat = 3
    /// Wide enough for either, with room for the heart to rise.
    private static let size = CGSize(width: 7 * scale, height: 16 * scale)
    private static let heart = picture([
        ".XX.XX.",
        "XoXXXXX",
        "XXXXXXX",
        ".XXXXX.",
        "..XXX..",
        "...X...",
    ], ["X": 0xe8375a, "o": 0xffd0d9])
    private static let alert = picture([
        "KKKK",
        "KYYK",
        "KYYK",
        "KYYK",
        "KYYK",
        "KKKK",
        "KYYK",
        "KKKK",
    ], ["K": 0x5a3a12, "Y": 0xffc23d])

    private var panel: NSPanel?
    private let layer = CALayer()
    private var hiding: DispatchWorkItem?
    private(set) var kind: Kind?

    func show(_ kind: Kind) {
        hiding?.cancel()
        layer.removeAllAnimations()
        if panel == nil {
            let view = NSView(frame: NSRect(origin: .zero, size: Self.size))
            view.wantsLayer = true
            view.layer?.addSublayer(layer)
            layer.magnificationFilter = .nearest
            panel = NSPanel.floating(view)
            panel?.ignoresMouseEvents = true
        }
        self.kind = kind
        guard let image = kind == .heart ? Self.heart : Self.alert else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let w = CGFloat(image.width) * Self.scale
        layer.contents = image
        layer.frame = CGRect(x: (Self.size.width - w) / 2, y: 0, width: w, height: CGFloat(image.height) * Self.scale)
        CATransaction.commit()
        panel?.orderFrontRegardless()
        guard kind == .heart else { return }

        let rise = CABasicAnimation(keyPath: "transform.translation.y")
        rise.toValue = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : Self.size.height - layer.frame.height
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        (fade.values, fade.keyTimes) = ([1, 1, 0], [0, 0.6, 1])
        let both = CAAnimationGroup()
        both.animations = [rise, fade]
        (both.duration, both.isRemovedOnCompletion, both.fillMode) = (1.3, false, .forwards)
        layer.add(both, forKey: "heart")
        let end = DispatchWorkItem { [weak self] in self?.hide() }
        hiding = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3, execute: end)
    }

    func hide() {
        hiding?.cancel()
        kind = nil
        panel?.orderOut(nil)
    }

    /// With the middle of its lower edge here.
    func place(_ at: CGPoint) {
        panel?.setFrameOrigin(NSPoint(x: at.x - Self.size.width / 2, y: at.y))
    }

    private static func picture(_ rows: [String], _ colors: [Character: UInt32]) -> CGImage? {
        guard let c = CGContext(data: nil, width: rows[0].count, height: rows.count, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        for (y, row) in rows.enumerated() {
            for (x, letter) in row.enumerated() {
                guard let v = colors[letter] else { continue }
                c.setFillColor(PixelGrid.color(v))
                c.fill(CGRect(x: x, y: rows.count - 1 - y, width: 1, height: 1))
            }
        }
        return c.makeImage()
    }
}
