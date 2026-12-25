import AppKit
import Combine

/// A potted cherry tree at the bottom of the main screen. It grows with every day something
/// gets done, and blooms as today's tasks do.
@MainActor
final class Tree {
    private static let scale: CGFloat = 3
    private static let size = CGSize(width: CGFloat(TreeArt.width) * scale, height: CGFloat(TreeArt.height) * scale)
    private static let potSize = CGSize(width: CGFloat(TreeArt.potHalf * 2 + 1) * scale, height: CGFloat(TreeArt.pot + 1) * scale)

    private struct Petal {
        var layer: CALayer
        var x: Double, y: Double
        var speed = Double.random(in: 7...12), phase = Double.random(in: 0...6)
    }

    private unowned let store: Store
    private var watch: Set<AnyCancellable> = []

    /// Clicks go through the tree; only the pot can be picked up.
    private var crown: NSPanel?
    private var pot: NSPanel?
    private let crownView = PixelView(size: size, label: "Cherry tree")
    private let potView = PixelView(size: potSize, label: "Cherry tree's pot")
    /// The middle of the pot.
    private var x: CGFloat = 0
    private var held = false

    private var shown: (age: Double, bloom: Double)?
    private var petals: [Petal] = []
    private var falling: Timer?
    private var breeze: Timer?

    init(store: Store) {
        self.store = store
        // The published value arrives before the change itself, so look on the next turn.
        store.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in self?.look() }.store(in: &watch)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.stand() } }.store(in: &watch)
        look()
    }

    private func look() {
        guard store.data.settings.showTree == true else { return leave() }
        if crown == nil { arrive() }
        let age = TreePlan.size(days: TreePlan.days(store.data)), bloom = TreePlan.bloom(store.data, stats: store.stats)
        guard shown?.age != age || shown?.bloom != bloom else { return }
        let before = shown?.bloom
        shown = (age, bloom)
        if let image = TreeArt.tree(size: age, bloom: bloom) { crownView.show(image) }
        breeze?.invalidate()
        guard bloom >= 1, age >= 0.2 else { return }
        if let before, before < 1 { for n in 0..<24 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(n) * 0.3) { [weak self] in self?.drop() } } }
        // Then one now and again for the rest of the day.
        let t = Timer(timeInterval: 12, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.drop() } }
        t.tolerance = 6
        RunLoop.main.add(t, forMode: .common)
        breeze = t
    }

    /// The middle of its pot, while it stands there.
    var standing: CGFloat? { crown == nil || held ? nil : x }

    // MARK: Windows

    private func arrive() {
        let c = NSPanel.floating(crownView), p = NSPanel.floating(potView)
        c.ignoresMouseEvents = true
        // Below the cat, which walks in front of it.
        for panel in [c, p] { panel.level = NSWindow.Level(NSWindow.Level.floating.rawValue - 1) }
        if let image = TreeArt.potImage { potView.show(image) }
        potView.onDrag = { [weak self] by in self?.drag(by.width) }
        potView.onDrop = { [weak self] in self?.put() }
        (crown, pot) = (c, p)
        stand()
        c.orderFrontRegardless()
        p.orderFrontRegardless()
    }

    private func leave() {
        guard crown != nil else { return }
        breeze?.invalidate()
        falling?.invalidate()
        falling = nil
        petals.forEach { $0.layer.removeFromSuperlayer() }
        crown?.orderOut(nil)
        pot?.orderOut(nil)
        (crown, pot, shown, petals, held) = (nil, nil, nil, [], false)
    }

    /// The screen with the menu bar, without the Dock.
    private var screen: NSRect? { NSScreen.screens.first?.visibleFrame }

    private func stand() {
        guard crown != nil, !held, let f = screen else { return }
        x = f.minX + f.width * CGFloat(store.data.settings.treeAt ?? 0.92)
        place()
    }

    private func place() {
        guard let f = screen else { return }
        let half = Self.size.width / 2
        x = min(f.maxX - half, max(f.minX + half, x)).rounded()
        crown?.setFrameOrigin(NSPoint(x: x - half, y: f.minY))
        // The pot's middle pixel is half a pixel right of the picture's middle.
        pot?.setFrameOrigin(NSPoint(x: x - half + CGFloat(TreeArt.middle - TreeArt.potHalf) * Self.scale, y: f.minY))
    }

    private func drag(_ by: CGFloat) {
        held = true
        x += by
        place()
    }

    private func put() {
        guard held, let f = screen else { return }
        held = false
        let at = Double((x - f.minX) / f.width)
        store.arrange { $0.settings.treeAt = at }
    }

    // MARK: Petals

    private func drop() {
        guard let shown, shown.bloom >= 1, shown.age >= 0.2, crown?.occlusionState.contains(.visible) == true,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let layer = CALayer()
        layer.backgroundColor = TreeArt.color(TreeArt.pinks.dropFirst().randomElement()!)
        layer.frame = CGRect(x: 0, y: 0, width: Self.scale * 2, height: Self.scale)
        crownView.layer?.addSublayer(layer)
        petals.append(Petal(layer: layer, x: Double(TreeArt.middle) + .random(in: -22...22) * shown.age,
                            y: Double(TreeArt.pot) + .random(in: 16...30) * shown.age))
        move()
        guard falling == nil else { return }
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.fall() } }
        RunLoop.main.add(t, forMode: .common)
        falling = t
    }

    private func fall() {
        for i in petals.indices {
            petals[i].y -= petals[i].speed * 0.1
            petals[i].phase += 0.25
        }
        petals.filter { $0.y < 0 }.forEach { $0.layer.removeFromSuperlayer() }
        petals.removeAll { $0.y < 0 }
        move()
        if petals.isEmpty { falling?.invalidate(); falling = nil }
    }

    /// Whole pixels only, like everything else here.
    private func move() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for p in petals {
            p.layer.frame.origin = CGPoint(x: (p.x + sin(p.phase) * 2.5).rounded() * Double(Self.scale), y: max(0, p.y).rounded() * Double(Self.scale))
        }
        CATransaction.commit()
    }
}
