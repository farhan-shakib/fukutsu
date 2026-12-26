import AppKit

extension NSWindow.Level {
    /// From back to front: the cat behind a plant, the plant, and the cat in front of it.
    static let catBehind = NSWindow.Level(2), plant = NSWindow.Level(3), cat = NSWindow.Level(4)
}

extension NSPanel {
    /// A see-through window above other apps, on every desktop but not over full-screen apps.
    static func floating(_ content: NSView) -> NSPanel {
        let p = NSPanel(contentRect: content.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .cat
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        (p.isOpaque, p.backgroundColor, p.hasShadow, p.hidesOnDeactivate) = (false, .clear, false, false)
        p.isReleasedWhenClosed = false
        p.contentView = content
        return p
    }
}

/// Draws one picture with sharp pixels, and can be picked up.
final class PixelView: NSView {
    /// Pressed, at this point of the screen.
    var onGrab: ((NSPoint) -> Void)?
    var onDrag: ((CGSize) -> Void)?
    var onDrop: (() -> Void)?
    /// The pointer came over it.
    var onPoint: (() -> Void)?
    private let picture = CALayer()
    private var from: NSPoint?

    init(size: CGSize, label: String) {
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        picture.frame = bounds
        picture.magnificationFilter = .nearest
        layer?.addSublayer(picture)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(label)
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(_ image: CGImage, flipped: Bool = false) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.contents = image
        picture.setAffineTransform(CGAffineTransform(scaleX: flipped ? -1 : 1, y: 1))
        CATransaction.commit()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.bounds.size = size
        picture.position = CGPoint(x: size.width / 2, y: size.height / 2)
        CATransaction.commit()
    }

    /// On the screen, as this window moves along with the pointer.
    private func point(_ event: NSEvent) -> NSPoint {
        guard let p = event.cgEvent?.location, let main = NSScreen.screens.first else { return NSEvent.mouseLocation }
        return NSPoint(x: p.x, y: main.frame.maxY - p.y)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { onPoint?() }

    override func mouseDown(with event: NSEvent) {
        let now = point(event)
        from = now
        onGrab?(now)
    }
    override func mouseDragged(with event: NSEvent) {
        let now = point(event)
        if let from { onDrag?(CGSize(width: now.x - from.x, height: now.y - from.y)) }
        from = now
    }
    override func mouseUp(with event: NSEvent) { from = nil; onDrop?() }
}
