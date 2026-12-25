import AppKit
import Combine

/// A stage to look at while trying out the plants.
enum PlantStage: String, CaseIterable {
    case seed = "Seed", sprout = "Sprout", half = "Half", buds = "Buds", bloom = "Bloom", night = "Night"

    var part: Double {
        switch self {
        case .seed: 0
        case .sprout: 0.2
        case .half: 0.5
        case .buds: 0.8
        case .bloom, .night: 1
        }
    }
}

/// The plant that is out, at the bottom of the main screen.
@MainActor
final class PlantWindow {
    private static let scale: CGFloat = 3
    private static let size = CGSize(width: CGFloat(PixelGrid.width) * scale, height: CGFloat(PixelGrid.height) * scale)

    private struct Petal {
        var layer: CALayer
        var x: Double, y: Double
        var speed = Double.random(in: 7...12), phase = Double.random(in: 0...6)
    }
    private struct Look: Equatable {
        var plant: Plant, part: Double, night: Bool, shut: Bool
    }

    private unowned let store: Store
    private var watch: Set<AnyCancellable> = []
    private var clock: Timer?

    /// Clicks go through the plant; only the pot can be picked up.
    private var front: NSPanel?
    private var pot: NSPanel?
    /// The far side of the pergola, with room for the cat in between.
    private var back: NSPanel?
    private let frontView = PixelView(size: size, label: "Plant")
    private let backView = PixelView(size: size, label: "Plant")
    private let potView = PixelView(size: CGSize(width: 1, height: 1), label: "Pot")
    /// The middle of the pot.
    private var x: CGFloat = 0
    private var held = false

    private var shown: Look?
    private var picture: PlantPicture?
    private var finished: Bool?
    private var petals: [Petal] = []
    private var falling: Timer?
    private var breeze: Timer?
    private var shut = false
    private var snapped = Date.distantPast

    /// The plant has just come into full bloom.
    var onBloom: (() -> Void)?

    init(store: Store) {
        self.store = store
        // The published value arrives before the change itself, so look on the next turn.
        store.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in self?.look() }.store(in: &watch)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.stand() } }.store(in: &watch)
        look()
    }

    private func look() {
        guard let plant = store.data.garden.plant else { return leave() }
        let stage = store.stage
        let now = Look(plant: plant, part: stage?.part ?? store.data.garden.part(plant),
                       night: stage.map { $0 == .night } ?? GardenPlan.isNight(TimeRange.minutes(Date())), shut: shut)
        let before = shown
        if before != now {
            if before?.plant != plant { clear() }
            let p = PlantArt.picture(plant, now.part, night: now.night, shut: now.shut)
            (shown, picture) = (now, p)
            if front == nil { arrive() }
            draw(p, plant)
            before?.plant == plant ? place() : stand()
        }
        let done = CatPlan.mood(store.data, stats: store.stats) == .finished
        if done, finished == false, now.part >= 0.7 { shower() }
        finished = done
        if stage != nil {
            if let before, before.plant == plant, before.part < 1, now.part >= 1 { shower() }
        } else if now.part >= 1, store.data.garden[plant].cheered != true, Self.someoneIsHere {
            store.arrange { $0.garden.plants[plant.rawValue]?.cheered = true }
            shower()
            onBloom?()
        }
        blow(done && now.part >= 0.7)
    }

    /// Full bloom can come at midnight, and is worth being seen.
    private static var someoneIsHere: Bool {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) < 60
    }

    // MARK: For the cat

    /// The middle of the plant, while it stands there.
    var standing: CGFloat? { front == nil || held ? nil : x }
    /// How far its pot reaches to either side.
    var reach: CGFloat { (picture?.potFrame.width ?? 0) / 2 * Self.scale }
    /// The cat walks through it instead of past it.
    var isArch: Bool { shown?.plant == .wisteria }
    /// How far above the floor the cat stands at `at`: the pergola's path runs a little behind its edge.
    func rise(at: CGFloat) -> CGFloat {
        guard isArch, let standing, shown?.part ?? 0 >= 0.3 else { return 0 }
        let inside = CGFloat(PlantArt.pathHalf) - abs(at - standing) / Self.scale
        return (min(CGFloat(PlantArt.pathRow), max(0, inside / 2))).rounded() * Self.scale
    }
    var hasFish: Bool { shown?.plant == .waterLily && (shown?.part ?? 0) >= 0.3 }
    var isTrap: Bool { shown?.plant == .flytrap && shown?.part == 1 }

    /// The flytrap closes as the cat goes by, but not every time. True when it did.
    func snap(surely: Bool) -> Bool {
        guard isTrap, !shut, surely || (Date().timeIntervalSince(snapped) > 90 && Double.random(in: 0...1) < 0.4) else { return false }
        (shut, snapped) = (true, Date())
        look()
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            self?.shut = false
            self?.look()
        }
        return true
    }

    // MARK: Windows

    private func arrive() {
        let f = NSPanel.floating(frontView), p = NSPanel.floating(potView), b = NSPanel.floating(backView)
        f.ignoresMouseEvents = true
        b.ignoresMouseEvents = true
        (f.level, p.level, b.level) = (.plant, .plant, .plantBack)
        potView.onDrag = { [weak self] by in self?.drag(by.width) }
        potView.onDrop = { [weak self] in self?.put() }
        (front, pot, back) = (f, p, b)
        f.orderFrontRegardless()
        p.orderFrontRegardless()
        // The clock decides which flowers are open.
        let t = Timer(timeInterval: 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        t.tolerance = 10
        RunLoop.main.add(t, forMode: .common)
        clock = t
    }

    private func draw(_ p: PlantPicture, _ plant: Plant) {
        if let image = p.front { frontView.show(image) }
        if let image = p.pot { potView.show(image) }
        if let image = p.back {
            backView.show(image)
            back?.orderFrontRegardless()
        } else {
            back?.orderOut(nil)
        }
        frontView.setAccessibilityLabel(plant.name)
        potView.setAccessibilityLabel("Pot of the \(plant.name)")
        backView.setAccessibilityElement(false)
    }

    private func leave() {
        guard front != nil else { return }
        clock?.invalidate()
        clear()
        for p in [front, pot, back] { p?.orderOut(nil) }
        (front, pot, back, shown, picture, finished, held) = (nil, nil, nil, nil, nil, nil, false)
    }

    /// The screen with the menu bar, without the Dock.
    private var screen: NSRect? { NSScreen.screens.first?.visibleFrame }

    private func stand() {
        guard front != nil, !held, let f = screen else { return }
        x = f.minX + f.width * CGFloat(store.data.settings.treeAt ?? 0.92)
        place()
    }

    private func place() {
        guard let f = screen, let shown, let picture else { return }
        // Room for the grown plant, so that it doesn't move over as it grows.
        let sides = PlantArt.picture(shown.plant, 1).sides
        x = min(f.maxX - (CGFloat(sides.upperBound) + 0.5) * Self.scale, max(f.minX - (CGFloat(sides.lowerBound) - 0.5) * Self.scale, x)).rounded()
        // The middle pixel is half a pixel right of the picture's middle.
        let left = x - (CGFloat(PixelGrid.middle) + 0.5) * Self.scale
        for p in [front, back] { p?.setFrameOrigin(NSPoint(x: left, y: f.minY)) }
        let r = picture.potFrame
        pot?.setFrame(NSRect(x: left + r.minX * Self.scale, y: f.minY, width: r.width * Self.scale, height: r.height * Self.scale), display: true)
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

    private func shower() {
        for n in 0..<24 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(n) * 0.3) { [weak self] in self?.drop() } }
    }

    /// One petal now and again for the rest of a finished day.
    private func blow(_ on: Bool) {
        guard on != (breeze != nil) else { return }
        breeze?.invalidate()
        breeze = nil
        guard on else { return }
        let t = Timer(timeInterval: 12, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.drop() } }
        t.tolerance = 6
        RunLoop.main.add(t, forMode: .common)
        breeze = t
    }

    private func clear() {
        blow(false)
        falling?.invalidate()
        falling = nil
        petals.forEach { $0.layer.removeFromSuperlayer() }
        petals = []
        shut = false
    }

    private func drop() {
        guard let shown, let picture, shown.part >= 0.7, front?.occlusionState.contains(.visible) == true,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let layer = CALayer()
        layer.backgroundColor = PixelGrid.color(PlantArt.petals(shown.plant).randomElement()!)
        layer.frame = CGRect(x: 0, y: 0, width: Self.scale * 2, height: Self.scale)
        frontView.layer?.addSublayer(layer)
        let left = Double(picture.sides.lowerBound) * 0.8, right = Double(picture.sides.upperBound) * 0.8, soil = Double(picture.soil), high = Double(picture.top) - soil
        petals.append(Petal(layer: layer, x: Double(PixelGrid.middle) + .random(in: left...right), y: soil + high * .random(in: 0.5...0.9)))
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
