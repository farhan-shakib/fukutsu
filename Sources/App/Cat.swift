import SwiftUI
import Combine

/// The main window, opened from places that have no SwiftUI environment.
@MainActor
enum MainWindow {
    static var open: (() -> Void)?
    static var isShown: Bool { NSApp.windows.contains { $0.identifier?.rawValue.hasPrefix("main") == true && ($0.isVisible || $0.isMiniaturized) } }
    static func show() {
        open?()
        NSApp.activate(ignoringOtherApps: true)
    }
}

/// The cats' pictures: rows of 50 × 50 frames, with the cat standing on row 31.
enum CatClip: String {
    case idle = "Idle", itch = "Itch", lieDown = "LieDown", lickPaw = "LickPaw", lickLeg = "LickLeg", meow = "Meow"
    case run = "Run", sit = "Sit", rest = "Rest", sleep = "Sleep", stretch = "Stretch", walk = "Walk"
    /// The tail, the eyes and the paws while he stays where he is. Drawn by Support/calm.swift.
    case calm = "Calm"
    /// Losing his grip on a slope, and sliding down it on his belly. Drawn by Support/slip.swift.
    case slip = "Slip"

    /// The part of a frame that any cat draws in. The cat is in the middle of it.
    static let size = CGSize(width: 30, height: 17)
    @MainActor private static var loaded: [String: [CGImage]] = [:]

    /// Empty when that cat doesn't have the clip: the third one never scratches.
    @MainActor func frames(_ cat: Int) -> [CGImage] {
        let key = "\(cat)/\(rawValue)"
        if let f = Self.loaded[key] { return f }
        var out: [CGImage] = []
        if let url = Bundle.main.url(forResource: rawValue, withExtension: "png", subdirectory: "Cat/\(cat)"),
           let data = try? Data(contentsOf: url), let sheet = NSBitmapImageRep(data: data)?.cgImage {
            out = (0..<sheet.width / 50).compactMap {
                sheet.cropping(to: CGRect(origin: CGPoint(x: $0 * 50 + 10, y: 15), size: Self.size))
            }
        }
        Self.loaded[key] = out
        return out
    }

    /// Held by the nape: the feet swung from 3 pixels behind to 3 ahead, each with two poses of the legs.
    /// Drawn by Support/hang.swift.
    static let hangSize = CGSize(width: 26, height: 26)
    /// The nape's middle from the left, and the row of the hind paws from the bottom.
    static let nape: CGFloat = 12, paws: CGFloat = 4
    @MainActor static func hanging(_ cat: Int, sway: Int, pose: Int) -> CGImage? {
        let key = "\(cat)/Hang"
        if loaded[key] == nil {
            var out: [CGImage] = []
            if let url = Bundle.main.url(forResource: "Hang", withExtension: "png", subdirectory: "Cat/\(cat)"),
               let data = try? Data(contentsOf: url), let sheet = NSBitmapImageRep(data: data)?.cgImage {
                out = (0..<14).compactMap { sheet.cropping(to: CGRect(origin: CGPoint(x: $0 * 26, y: 0), size: hangSize)) }
            }
            loaded[key] = out
        }
        let n = (max(-3, min(3, sway)) + 3) * 2 + pose
        return loaded[key].flatMap { n < $0.count ? $0[n] : nil }
    }
}

/// A cat that lives along the bottom of the screen, shows how the day is going
/// and brings up tasks when they are due.
@MainActor
final class Cat {
    private struct Step {
        var clip: CatClip
        var seconds = 0.0
        /// The whole clip this many times over, instead of `seconds`.
        var times = 0
        /// Frames a second; 0 holds the last frame.
        var speed = 8.0
        /// Where to go instead of staying `seconds` in place.
        var to: CGFloat?
        /// These pictures of the clip instead of all of them.
        var part: [Int]?
        /// How far the yarn has rolled at each of them.
        var rolls: [Int] = []
        /// Behind the plant instead of in front of it.
        var behind = false
        /// With an exclamation mark above its head.
        var alert = false
        var first: (() -> Void)?
        var then: (() -> Void)?

        static func once(_ clip: CatClip, times: Int = 1, speed: Double = 8) -> Step {
            Step(clip: clip, times: times, speed: speed)
        }
        static func hold(_ clip: CatClip, _ seconds: ClosedRange<Double>) -> Step {
            Step(clip: clip, seconds: .random(in: seconds), speed: 0)
        }
    }

    private static let scale: CGFloat = 3
    private static let size = CGSize(width: CatClip.size.width * scale, height: CatClip.size.height * scale)
    private static let hangSize = CGSize(width: CatClip.hangSize.width * scale, height: CatClip.hangSize.height * scale)

    private unowned let store: Store
    private let plant: PlantWindow
    private var watch: Set<AnyCancellable> = []
    private var clock: Timer?

    private var panel: NSPanel?
    private let view = PixelView(size: size, label: "Your companion")
    private var bubble: NSPanel?
    /// Where the bubble stays while the cat paces under it.
    private var post: CGFloat = 0
    private var asked = Date()
    private var nags = 0
    private let sign = Sign()
    private let yarn = Yarn()
    private lazy var button = PlayButton { [weak self] in self?.surprise() }

    private var steps: [Step] = []
    /// Whether the first step has begun.
    private var started = false
    /// In the middle of something that a new task or another tick shouldn't cut short.
    private var busy = false
    private var began = Date()
    private var last = Date()
    private var timer: Timer?
    private var facesLeft = true
    /// Which of them it is.
    private var cat = 1
    /// The middle of the cat's feet.
    private var spot = CGPoint.zero
    private var fall: CGFloat = 0
    private var leaping = false
    /// Sliding while the Mac is tilted: how fast to the right, and whether he sleeps through it.
    private var slip: CGFloat = 0
    private var slipping = false
    private var dozing = false
    /// He lost his grip, and is on his belly.
    private var fallen = false
    /// Seconds he runs against the slope, his front slips down, and he reaches out.
    private static let scramble = 0.4, trip = 0.15, reach = 0.3
    private let motion = Motion()
    /// How far the Mac leans to the right, and whether he has stopped caring until it is level again.
    private var lean = 0.0
    private var settled = false
    /// The Mac is awake and unlocked, and he is on its own screen.
    private var watched = false
    private var held = false
    /// The hand that holds it, and how fast that moves sideways.
    private var hand = CGPoint.zero
    private var handWas = CGPoint.zero
    private var pull: CGFloat = 0
    /// How far its feet swing to the right, in pixels of the picture, and how fast.
    private var sway: CGFloat = 0
    private var swaying: CGFloat = 0
    private var played: Play?
    private var tricked: Trick?
    /// How many things it still does before the next nap beside the plant.
    private var playful = 0

    private var mood: CatPlan.Mood?
    private var done: Int?
    /// What it asks about: something to do, or a plant in full bloom.
    private enum Ask {
        case item(Timetable.Item), plant(Plant)
        var isPlant: Bool { if case .plant = self { true } else { false } }
    }
    private var item: Ask?
    /// It asked for the next plant today.
    private var offered = false
    private var later: [UUID: Int] = [:]
    /// Being done right now, so it is asked about only at its deadline.
    private var doing: Set<UUID> = []
    private var day = ""

    init(store: Store, plant: PlantWindow) {
        self.store = store
        self.plant = plant
        // The published value arrives before the change itself, so look on the next turn.
        store.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in self?.look() }.store(in: &watch)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.settle() } }.store(in: &watch)
        let c = Timer(timeInterval: 15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        c.tolerance = 5
        RunLoop.main.add(c, forMode: .common)
        clock = c
        plant.onBloom = { [weak self] in self?.admire() }
        MotionSensor.tidy()
        motion.onLean = { [weak self] in self?.leaned($0) }
        motion.needed = { [weak self] in self?.needsMotion == true }
        let w = NSWorkspace.shared.notificationCenter, all = DistributedNotificationCenter.default()
        let changes = [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.willSleepNotification,
                       NSWorkspace.didWakeNotification, NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification,
                       NSWorkspace.accessibilityDisplayOptionsDidChangeNotification].map { w.publisher(for: $0) }
            + ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"].map { all.publisher(for: Notification.Name($0)) }
            + [NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)]
        for c in changes {
            // Once more after a moment, when the change is complete.
            c.receive(on: RunLoop.main).sink { [weak self] _ in self?.checkMotion() }.store(in: &watch)
            c.delay(for: 1, scheduler: RunLoop.main).sink { [weak self] _ in self?.checkMotion() }.store(in: &watch)
        }
        look()
    }

    // MARK: What it knows

    private func look() {
        defer { checkMotion() }
        guard store.data.settings.catIsOn else { return leave() }
        let chosen = store.data.settings.cat ?? 1
        let changed = cat != chosen
        cat = chosen
        if panel == nil { arrive() } else if changed, !held { tick() }
        if day != store.today { (day, later, doing, done, offered) = (store.today, [:], [], nil, false) }
        if store.spentPlant == nil { offered = false }

        let now = CatPlan.mood(store.data, stats: store.stats)
        let before = mood
        mood = now
        let tally = CatPlan.tally(store.data, stats: store.stats), more = tally.done > done ?? .max
        done = tally.done
        if let shown = item, !stands(shown) { dismiss() }
        if now != .asleep, more, now != .finished || before == .finished {
            cheer(CatPlan.hops(done: tally.done, left: tally.left), asleep: before == .asleep)
        } else if before != now {
            react(from: before, to: now)
        }
        guard !busy else { return }
        let asleep = before != .awake && before != .finished
        if let next = CatPlan.due(store.data, stats: store.stats, minute: TimeRange.minutes(Date()), later: later, doing: doing).first {
            // Something to do comes before the next plant, which can wait.
            if item?.isPlant == true { dismiss() }
            if item == nil { bringUp(.item(next), asleep: asleep) }
        } else if item == nil, let plant = nextPlant {
            bringUp(.plant(plant), asleep: asleep)
        }
    }

    /// The plant to ask about, once its bloom has been celebrated.
    private var nextPlant: Plant? {
        guard !offered, let p = store.spentPlant, store.data.garden[p].cheered == true else { return nil }
        return p
    }

    /// Whether it is still worth asking.
    private func stands(_ ask: Ask) -> Bool {
        switch ask {
        case .item(let i): CatPlan.open(store.data, stats: store.stats).contains { $0.id == i.id }
        case .plant(let p): store.spentPlant == p
        }
    }

    private func react(from before: CatPlan.Mood?, to now: CatPlan.Mood) {
        guard item == nil else { return }
        switch now {
        case .asleep: act(before == nil ? [] : [.once(.lieDown)])
        case .awake: act(before == .asleep ? [.once(.stretch)] : [])
        case .finished:
            guard before != nil, let area else { return act([]) }
            let up = (before == .asleep ? [.once(.stretch)] : []) + [hop()]
            if let at = plantSpot {
                // No nap yet when there is something to ask.
                act(up + laps(at) + (store.spentPlant == nil || offered ? nap(at) : []))
                playful = 3
            } else {
                // A lap to the far side and back towards the middle.
                let far = spot.x < (area.lowerBound + area.upperBound) / 2 ? area.upperBound : area.lowerBound
                act(up + [go(.run, far), go(.run, (area.lowerBound + area.upperBound) / 2), .once(.lieDown)])
            }
            busy = true
        }
    }

    /// Around the plant twice, behind it and back in front.
    private func laps(_ at: CGFloat) -> [Step] {
        guard let area else { return [] }
        let far = max(120, plant.reach + 60), sides = [max(area.lowerBound, at - far), min(area.upperBound, at + far)]
        let (near, other) = spot.x < at ? (sides[0], sides[1]) : (sides[1], sides[0])
        var back = go(.run, other), front = go(.run, near)
        (back.behind, front.behind) = (true, false)
        return [front, back, front, back, front, hop()]
    }

    /// The plant is in full bloom.
    private func admire() {
        guard panel != nil, !held, !busy, item == nil, let at = plantSpot else { return }
        act((mood == .asleep ? [.once(.stretch)] : []) + [hop()] + laps(at))
        busy = true
    }

    /// The flytrap closed right beside it.
    private func startle() {
        act([hop(.alert), away(.run, 250...450), .hold(.sit, 2...3)])
        busy = true
    }

    /// Sits down in front of the bowl and follows the fish.
    private func watchFish(_ at: CGFloat) -> [Step] {
        let beside = plant.reach + 38, left = spot.x < at
        var stare = Step.hold(.sit, 5...9)
        stare.first = { [weak self] in self?.facesLeft = !left }
        return [go(.walk, at + (left ? -beside : beside)), stare, .once(.meow, times: 2, speed: 6), .hold(.sit, 3...6)]
    }

    /// From one side of it to the other.
    private func cross(_ at: CGFloat) -> [Step] {
        let far = plant.reach + 60, left = spot.x < at
        return [go(.walk, at + (left ? -far : far)), go(.walk, at + (left ? far : -far)), .hold(.sit, 1.5...3)]
    }

    /// For a finished task. Several in a row are one celebration.
    private func cheer(_ hops: Int, asleep: Bool) {
        guard !busy, item == nil || bubble != nil else { return }
        let dash = hops > 1 && item == nil ? [away(.run, 200...350), .hold(.sit, 1.5...3)] : []
        act((asleep ? [.once(.stretch)] : []) + (0..<hops).map { _ in hop() } + dash)
        busy = true
    }

    /// Turns away from the pointer and lies down for a moment.
    private func sulk() {
        var down = Step.once(.lieDown)
        down.first = { [weak self] in
            guard let self else { return }
            facesLeft = NSEvent.mouseLocation.x > spot.x
        }
        act([down, .hold(.rest, 5...8)] + (mood == .asleep ? [] : [.once(.stretch)]))
        busy = true
    }

    /// A jump on the spot, with a heart or an exclamation mark.
    private func hop(_ kind: Sign.Kind = .heart) -> Step {
        var s = Step(clip: .idle, seconds: 0.15, speed: 0)
        s.alert = kind == .alert
        s.first = { [weak self] in
            guard let self else { return }
            if kind == .heart { sign.show(.heart) }
            guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return place() }
            leaping = true
            fall = -470
            spot.y = floor + 1
            place()
        }
        return s
    }

    private func calm(_ part: [Int], times: Int = 1, speed: Double) -> Step {
        var s = Step.once(.calm, times: times, speed: speed)
        s.part = part
        return s
    }
    /// The tip of his tail goes up, and up again a little lower.
    private func flick(lying: Bool = false) -> Step {
        calm([0, 1, 2, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 1, 2, 2, 1, 0].map { $0 + (lying ? 4 : 0) }, speed: 8)
    }
    /// Looks at you, shuts his eyes for a second and opens them slowly.
    private func blink() -> Step { calm([0, 0, 8, 8, 9, 9, 9, 9, 9, 9, 8, 8, 8, 0, 0], speed: 6) }

    /// Sits for a while, with now and then a flick of the tail or a slow blink.
    private func sit(_ seconds: ClosedRange<Double>) -> [Step] {
        let still = Step.hold(.sit, seconds)
        switch Int.random(in: 0..<10) {
        case 0..<4: return [still, flick(), .hold(.sit, 1...2)]
        case 4: return [still, blink(), .hold(.sit, 1...2)]
        default: return [still]
        }
    }
    /// Presses his front paws down one after the other, and lies down.
    private func knead() -> [Step] {
        var down = Step.once(.lieDown), rest = Step.once(.lieDown)
        (down.part, rest.part) = ([0, 1, 2, 3, 4], [5, 6, 7])
        return [down, calm([10, 10, 11, 12, 12, 10, 10, 13, 14, 14], times: 3, speed: 9), rest]
    }

    /// Pats a ball of yarn and lies down with it, without leaving his place.
    private func playYarn() -> [Step] {
        guard let area else { return [] }
        /// Sitting sideways, looking at it.
        func look(_ seconds: ClosedRange<Double>) -> Step {
            var s = Step.hold(.lieDown, seconds)
            s.part = [4]
            return s
        }
        /// Both paws on it, down in front with the tail up.
        func pat(_ times: Int) -> Step {
            var s = Step.once(.stretch, times: times, speed: 6)
            (s.part, s.rolls) = ([3, 4, 5, 4], [0, 0, 1, 1])
            return s
        }
        /// Pushes it off as far as his paws go, and pulls it back.
        func push() -> Step {
            var s = Step.once(.stretch, speed: 5)
            (s.part, s.rolls) = ([4, 5, 6, 7, 8, 7, 6, 5], [0, 1, 1, 2, 2, 1, 1, 0])
            return s
        }
        var see = look(1.2...2), down = Step.once(.lieDown)
        see.first = { [weak self] in
            guard let self else { return }
            // With room for it in front of him.
            if spot.x - area.lowerBound < 60 { facesLeft = false } else if area.upperBound - spot.x < 60 { facesLeft = true }
            yarn.show(at: CGPoint(x: spot.x, y: floor), left: facesLeft, level: panel?.level ?? .cat)
        }
        down.part = [4, 5, 6, 7]
        var rest = Step.hold(.rest, 5...9)
        rest.first = { [weak self] in self?.yarn.roll(1) }
        rest.then = { [weak self] in self?.yarn.hide() }
        return [see, pat(.random(in: 3...4)), push(), look(0.8...1.6), pat(.random(in: 2...4)), push(), pat(2), look(0.6...1), down, rest, .once(.stretch)]
    }

    /// The plant, if it stands where the cat can walk.
    private var plantSpot: CGFloat? { plant.standing.flatMap { x in area.flatMap { $0.contains(x) ? x : nil } } }

    /// Beside the pot, on the side with more room.
    private func nap(_ at: CGFloat) -> [Step] {
        guard let area else { return [] }
        let left = at - area.lowerBound > area.upperBound - at, beside = plant.reach + 42
        return [go(.walk, at + (left ? -beside : beside))] + knead() + [.hold(.sleep, 60...180), .once(.stretch)]
    }

    private func bringUp(_ next: Ask, asleep: Bool) {
        guard let area else { return }
        item = next
        button.hide()
        let x = spot.x + max(-240, min(240, (area.lowerBound + area.upperBound) / 2 - spot.x))
        var hurry = go(.run, x), meow = Step.once(.meow, times: 2, speed: 6)
        (hurry.alert, meow.alert) = (true, true)
        meow.then = { [weak self] in self?.speak() }
        act((asleep ? [.once(.stretch)] : []) + [hurry, meow])
    }

    /// What to do when there is nothing left to do.
    private func pass() -> [Step] {
        if item?.isPlant == false, bubble != nil, nags < CatPlan.nags, Date().timeIntervalSince(asked) > Double(nags + 1) * CatPlan.nag * 60 {
            nags += 1
            return [go(.walk, post - 80), go(.walk, post + 80), go(.walk, post), .once(.meow, times: 3, speed: 6)]
        }
        // Stays by its bubble.
        if item != nil { return sit(3...6) + [[.once(.meow, times: 2, speed: 6), .once(.lickPaw, times: 3, speed: 6), .once(.idle, times: 2)].randomElement()!] }
        // Waits while he is pointed at.
        if button.shown, mood != .asleep { return sit(1.5...3) }
        switch mood ?? .asleep {
        case .asleep: return [.hold(.sleep, 600...900)]
        case .finished:
            guard let at = plantSpot, playful == 0 else { playful = max(0, playful - 1); return play() }
            playful = 3
            return nap(at)
        case .awake: return play()
        }
    }

    private enum Play: CaseIterable { case stroll, wander, dash, wash, scratch, stretch, look, lounge, fish, yarn }

    /// Awake he is always up to something: short pauses, never the same thing twice in a row.
    private func play() -> [Step] {
        let often: [Play] = [.stroll, .stroll, .stroll, .wander, .wander, .dash, .dash, .wash, .wash, .stretch, .look, .lounge, .yarn, .yarn]
            + (CatClip.itch.frames(cat).isEmpty ? [] : [.scratch]) + (plant.hasFish && plantSpot != nil ? [.fish, .fish] : [])
        let next = often.filter { $0 != played }.randomElement() ?? .stroll
        played = next
        let pause = sit(1.5...4)
        switch next {
        case .stroll: return [away(.walk, 120...420)] + pause
        case .wander: return [away(.walk, 80...200), .once(.idle), away(.walk, 80...260)] + pause
        case .dash: return [away(.run, 300...800), .once(.idle)] + pause
        case .wash: return [.once(.lickPaw, times: 4, speed: 6), .once(.lickLeg, times: 3, speed: 6)] + pause
        case .scratch: return [.once(.itch, times: 8, speed: 10)] + pause
        case .stretch: return [.once(.stretch), .once(.idle)]
        case .look: return [.once(.idle, times: 2), .once(.meow, speed: 6)] + pause
        case .lounge: return (Bool.random() ? knead() : [.once(.lieDown)]) + [.hold(.rest, 3...7), flick(lying: true), .hold(.rest, 2...5), .once(.stretch)]
        case .fish: return plantSpot.map(watchFish) ?? pause
        case .yarn: return playYarn()
        }
    }

    // MARK: Sliding

    private var needsMotion: Bool {
        Tilt.needed(store.data.settings, visible: watched && panel?.occlusionState.contains(.visible) == true, asking: item != nil,
                    reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }

    private func checkMotion() {
        watched = panel != nil && Motion.isWatched(screen)
        motion.check()
    }

    /// The Mac leans this far to the right.
    private func leaned(_ degrees: Double) {
        if degrees * lean <= 0 { settled = false }
        lean = degrees
        guard lean != 0, !settled, !slipping, panel != nil, !held, !busy, !leaping, item == nil, spot.y <= floor + 0.5 else { return }
        (slipping, fallen) = (true, false)
        dozing = steps.first?.clip == .sleep
        button.hide()
        sign.hide()
        if panel?.level != .cat { panel?.level = .cat }
        // Afterwards he looks at you, or washes as if nothing had happened.
        steps = dozing ? [.hold(.sleep, 60...180), .once(.stretch)]
            : [.hold(.idle, 0.3...0.6), .hold(.sit, 1...1.8), blink()] + (Bool.random() ? [.once(.lickPaw, times: 3, speed: 6)] : [.hold(.sit, 1...2)])
        started = false
        began = Date()
        last = began
        tick()
    }

    /// Down the slope, and braking once it is level. Whether he is still going.
    private func slide(_ passed: Double, _ now: Date) -> Bool {
        let pull = settled ? 0 : CGFloat(Tilt.pull(lean)), brake = 700 * CGFloat(passed)
        guard pull != 0 || abs(slip) > brake, let area, let f = screen?.visibleFrame else {
            (slip, slipping, began) = (0, false, now)
            yarn.hide()
            if fallen {
                // Gets up with a stretch, and never slipped.
                fallen = false
                steps.insert(contentsOf: [.hold(.rest, 0.3...0.6), .once(.stretch)], at: 0)
            }
            return false
        }
        slip = pull != 0 ? max(-900, min(900, slip + pull * CGFloat(passed))) : slip - (slip < 0 ? -brake : brake)
        yarn.slide(slip * CGFloat(passed) * 1.2, within: f)
        spot.x += slip * CGFloat(passed)
        // The edge of the screen stops him, without a bounce.
        if !area.contains(spot.x) {
            spot.x = min(area.upperBound, max(area.lowerBound, spot.x))
            (slip, settled) = (0, true)
        }
        // He runs against it, up the slope.
        if pull != 0, !dozing { facesLeft = pull > 0 }
        let t = now.timeIntervalSince(began)
        if !dozing, pull != 0, t > Self.scramble { fallen = true }
        let clip: CatClip = dozing ? .sleep : fallen ? (t < Self.scramble + Self.trip ? .stretch : .slip) : pull != 0 || abs(slip) > 240 ? .run : .stretch, frames = clip.frames(cat)
        // Paws going like mad, or out in front to brake. On his belly he only holds on.
        let n = switch clip {
        case .run: Int(t * 24) % max(1, frames.count)
        case .slip: t < Self.scramble + Self.trip + Self.reach ? 0 : 1
        case .stretch: 5
        default: 0
        }
        if frames.indices.contains(n) { view.show(frames[n], flipped: facesLeft) }
        place()
        return true
    }

    // MARK: The button beside him

    /// Stops for the pointer, unless it only passes by, and shows the button.
    private func notice() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, let panel, let f = screen?.visibleFrame, panel.frame.contains(NSEvent.mouseLocation) else { return }
            // Not while he is on his way with a task.
            guard !held, !slipping, !button.shown, item == nil || bubble != nil else { return }
            button.show(beside: panel.frame, in: f)
            if !busy, item == nil, steps.first?.to != nil { act([.hold(.sit, 2...3)]) }
        }
    }

    private enum Trick: CaseIterable { case hop, jumps, startle, dash, laps, wash, scratch, stretch, meow, blink, knead, fish, yarn }

    /// Anything he can do, never the same twice in a row.
    private func surprise() {
        guard panel != nil, !held, item == nil || bubble != nil else { return }
        let next = Trick.allCases.filter { $0 != tricked && !trick($0).isEmpty }.randomElement() ?? .hop
        tricked = next
        let asleep = mood == .asleep && item == nil
        act((asleep ? [.once(.stretch)] : []) + trick(next) + (asleep ? [.once(.lieDown)] : []))
    }

    /// Empty for what he can't do now. With a bubble open he stays under it.
    private func trick(_ t: Trick) -> [Step] {
        let free = item == nil
        switch t {
        case .hop: return [hop(), .hold(.sit, 1...2)]
        case .jumps: return [hop(), hop(), hop(), .hold(.sit, 1...2)]
        case .startle: return free ? [hop(.alert), away(.run, 250...450), .hold(.sit, 2...3)] : []
        case .dash: return free ? [away(.run, 300...800), .once(.idle)] : []
        case .laps: return free ? plantSpot.map(laps) ?? [] : []
        case .wash: return [.once(.lickPaw, times: 3, speed: 6), .once(.lickLeg, times: 2, speed: 6)]
        case .scratch: return CatClip.itch.frames(cat).isEmpty ? [] : [.once(.itch, times: 8, speed: 10)]
        case .stretch: return [.once(.stretch), .once(.idle)]
        case .meow: return [.once(.meow, times: 3, speed: 6)]
        case .blink: return [flick(), blink()]
        case .knead: return free ? knead() + [.hold(.rest, 3...5), .once(.stretch)] : []
        case .fish: return free && plant.hasFish ? plantSpot.map(watchFish) ?? [] : []
        case .yarn: return free ? playYarn() : []
        }
    }

    /// Some way off to either side, turning around where the screen ends.
    private func away(_ clip: CatClip, _ far: ClosedRange<CGFloat>) -> Step {
        guard let area else { return go(clip, spot.x) }
        let by = CGFloat.random(in: far), left = spot.x - by >= area.lowerBound, right = spot.x + by <= area.upperBound
        let goLeft = left == right ? Bool.random() : left
        return go(clip, spot.x + (goLeft ? -by : by))
    }

    // MARK: Moving

    /// Where its middle can be on the screen it is on.
    private var area: ClosedRange<CGFloat>? {
        guard let f = screen?.visibleFrame else { return nil }
        let half = Self.size.width / 2
        return f.minX + half...max(f.minX + half, f.maxX - half)
    }

    private var screen: NSScreen? { NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(spot) } ?? NSScreen.main ?? NSScreen.screens.first }
    private var floor: CGFloat { screen?.visibleFrame.minY ?? 0 }

    private func go(_ clip: CatClip, _ x: CGFloat) -> Step {
        Step(clip: clip, speed: clip == .run ? 14 : 9, to: area.map { min($0.upperBound, max($0.lowerBound, x)) } ?? x)
    }

    private func act(_ new: [Step]) {
        yarn.hide()
        steps = new
        (started, busy) = (false, false)
        began = Date()
        last = began
        tick()
    }

    /// Draws the moment and books the next one. Holding still costs nothing.
    private func tick() {
        timer?.invalidate()
        guard panel != nil else { return }
        let now = Date(), passed = min(0.1, now.timeIntervalSince(last))
        last = now
        if held { return swing(passed) }

        if spot.y > floor + 0.5 {
            fall += 2600 * passed
            spot.y = max(floor, spot.y - fall * passed)
            let run = CatClip.run.frames(cat)
            if leaping, run.count > 4 { view.show(run[fall < -150 ? 1 : fall < 150 ? 2 : 4], flipped: facesLeft) }
            place()
            return book(1.0 / 60)
        }
        fall = 0
        if leaping { (leaping, began) = (false, now) }
        if slipping, slide(passed, now) { return book(1.0 / 60) }
        if steps.isEmpty { (steps, began, started, busy) = (pass(), now, false, false) }
        if !started { return begin(steps[0]) }
        let step = steps[0], all = step.clip.frames(cat)
        let frames = step.part.map { $0.filter(all.indices.contains).map { all[$0] } } ?? all
        let seconds = step.times > 0 ? Double(frames.count * step.times) / step.speed : step.seconds
        let age = now.timeIntervalSince(began)

        if let to = step.to {
            let stride = CGFloat((step.clip == .run ? 420 : 70) * passed), left = to - spot.x
            // With Reduce Motion on, it is simply there.
            let there = abs(left) <= max(stride, 0.5) || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            if abs(left) > 0.5 { facesLeft = left < 0 }
            let was = spot.x
            spot.x = there ? to : spot.x + (left < 0 ? -stride : stride)
            place()
            if let at = plant.standing, (was < at) != (spot.x < at), !busy, item == nil, plant.snap() { return startle() }
            if there { return finish(step) }
            if !frames.isEmpty { view.show(frames[Int(age * step.speed) % frames.count], flipped: facesLeft) }
            return book(1.0 / 30)
        }
        if age >= seconds { return finish(step) }
        if let still = frames.last {
            let n = Int(age * step.speed) % frames.count
            view.show(step.speed == 0 ? still : frames[n], flipped: facesLeft)
            if step.rolls.indices.contains(n) { yarn.roll(step.rolls[n]) }
        }
        book(step.speed == 0 ? seconds - age : 1 / step.speed)
    }

    private func begin(_ step: Step) {
        started = true
        let level = step.behind ? NSWindow.Level.catBehind : .cat
        if panel?.level != level { panel?.level = level }
        if step.alert { if sign.kind != .alert { sign.show(.alert) } } else if sign.kind == .alert { sign.hide() }
        step.first?()
        place()
        book(0)
    }

    private func finish(_ step: Step) {
        steps.removeFirst()
        started = false
        began = Date()
        step.then?()
        book(0)
    }

    private func book(_ seconds: Double) {
        timer?.invalidate()
        let t = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        if seconds > 5 { t.tolerance = 2 }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func place() {
        panel?.setFrameOrigin(NSPoint(x: spot.x - Self.size.width / 2, y: spot.y))
        sign.place(CGPoint(x: spot.x + (facesLeft ? -24 : 24), y: spot.y + Self.size.height + 3))
        if button.shown, let panel { button.place(beside: NSRect(origin: NSPoint(x: panel.frame.minX, y: floor), size: Self.size)) }
        placeBubble()
    }

    /// Back onto the floor after the Dock or the screens changed.
    private func settle() {
        guard panel != nil, !held, let area else { return }
        spot.x = min(area.upperBound, max(area.lowerBound, spot.x))
        if spot.y < floor { spot.y = floor }
        post = spot.x
        place()
        carryOn()
        checkMotion()
    }

    /// After an interruption. If it was on its way with a task, the bubble still has to come.
    private func carryOn() {
        if item != nil, bubble == nil { speak() }
        act([])
    }

    // MARK: Windows

    private func arrive() {
        guard let f = NSScreen.main?.visibleFrame else { return }
        spot = CGPoint(x: f.minX + f.width * 0.8, y: f.minY)
        view.onGrab = { [weak self] in self?.grab($0) }
        view.onDrag = { [weak self] by in self?.drag(by) }
        view.onDrop = { [weak self] in self?.drop() }
        view.onPoint = { [weak self] in self?.notice() }
        view.setAccessibilityCustomActions([NSAccessibilityCustomAction(name: "Play with your companion") { [weak self] in
            MainActor.assumeIsolated { self?.surprise() }
            return true
        }])
        panel = NSPanel.floating(view)
        place()
        panel?.orderFrontRegardless()
    }

    private func leave() {
        guard panel != nil else { return }
        timer?.invalidate()
        dismiss()
        sign.hide()
        yarn.hide()
        button.hide()
        motion.stop()
        (leaping, slipping, fallen, slip) = (false, false, false, 0)
        panel?.orderOut(nil)
        if held { NSCursor.arrow.set() }
        view.setFrameSize(Self.size)
        (panel, mood, steps, held) = (nil, nil, [], false)
    }

    // MARK: Being held

    private func grab(_ at: CGPoint) {
        held = true
        (leaping, slipping, fallen, slip) = (false, false, false, 0)
        yarn.hide()
        button.hide()
        panel?.level = .cat
        sign.hide()
        (hand, handWas, pull, sway, swaying) = (at, at, 0, 0, 0)
        began = Date()
        last = began
        tick()
    }

    private func drag(_ by: CGSize) {
        guard held else { return }
        hand.x += by.width
        hand.y += by.height
        NSCursor.closedHand.set()
        hang()
    }

    /// The feet trail behind the hand, swing on when it stops, and settle.
    private func swing(_ passed: Double) {
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if passed > 0, !still {
            let t = CGFloat(passed)
            pull += ((hand.x - handWas.x) / t - pull) * min(1, t * 14)
            let rest = max(-3.4, min(3.4, -pull / 220))
            swaying += (110 * (rest - sway) - 5 * swaying) * t
            sway = max(-3.4, min(3.4, sway + swaying * t))
        }
        handWas = hand
        // Paddles while it is swung about, and gives a little kick now and then.
        let beat = Int(Date().timeIntervalSince(began) * 6), kicks = abs(swaying) > 8 || beat % 18 > 13
        let feet = Int(sway.rounded())
        if let image = CatClip.hanging(cat, sway: facesLeft ? -feet : feet, pose: kicks && !still ? beat % 2 : 0) { view.show(image, flipped: facesLeft) }
        NSCursor.closedHand.set()
        hang()
        book(1.0 / 60)
    }

    /// With its nape in the hand.
    private func hang() {
        let s = Self.hangSize, nape = CatClip.nape * Self.scale
        let corner = NSPoint(x: hand.x - (facesLeft ? s.width - nape : nape), y: hand.y - s.height + Self.scale)
        spot = CGPoint(x: corner.x + s.width / 2, y: corner.y + CatClip.paws * Self.scale)
        panel?.setFrame(NSRect(origin: corner, size: s), display: true)
        placeBubble()
    }

    private func drop() {
        guard held else { return }
        held = false
        NSCursor.arrow.set()
        if let area { spot.x = min(area.upperBound, max(area.lowerBound, spot.x)) }
        spot.y = max(floor, spot.y)
        fall = 0
        post = spot.x
        panel?.setContentSize(Self.size)
        place()
        if let f = CatClip.idle.frames(cat).first { view.show(f, flipped: facesLeft) }
        carryOn()
        checkMotion()
    }

    // MARK: Speaking

    private func speak() {
        guard let item, bubble == nil else { return }
        let text: String, action: String, other: String
        switch item {
        case .plant(let p): (text, action, other) = ("\(p.name) is in full bloom. What shall we grow next?", "Choose next", "Keep it")
        case .item(.task(let t)) where t.kind == .count: (text, action, other) = (t.name, "Enter number", "Later")
        case .item(let i): (text, action, other) = (i.name, "Done", "Later")
        }
        let body = CatBubble(name: text, action: action, other: other,
                             act: { [weak self] in self?.answer(done: true) },
                             doing: canStart(item) ? { [weak self] in self?.start() } : nil,
                             later: { [weak self] in self?.answer(done: false) })
        let host = FirstClickHost(rootView: body)
        host.frame.size = host.fittingSize
        // Or SwiftUI makes the window narrower a moment later, and the buttons are cut off.
        host.sizingOptions = []
        let p = NSPanel.floating(host)
        p.hasShadow = true
        bubble = p
        (post, asked, nags) = (spot.x, Date(), 0)
        placeBubble()
        p.orderFrontRegardless()
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: item.isPlant ? text : "\(text) is due", .priority: NSAccessibilityPriorityLevel.medium.rawValue])
    }

    private func placeBubble() {
        guard let bubble, let f = screen?.visibleFrame else { return }
        let w = bubble.frame.width
        let x = min(f.maxX - w - 8, max(f.minX + 8, (held ? spot.x : post) - w / 2))
        let top = held ? Self.hangSize.height + 8 : Self.size.height + 4
        let y = min(f.maxY - bubble.frame.height, (leaping ? floor : spot.y) + top)
        bubble.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func dismiss() {
        bubble?.orderOut(nil)
        (bubble, item) = (nil, nil)
        if panel != nil { act([]) }
    }

    /// Not once its deadline has passed: he couldn't come back for it.
    private func canStart(_ ask: Ask) -> Bool {
        guard case .item(let i) = ask else { return false }
        return i.deadline.map { TimeRange.minutes(Date()) < $0 } ?? true
    }

    /// It is being done now.
    private func start() {
        guard case .item(let i) = item else { return }
        doing.insert(i.id)
        later[i.id] = nil
        dismiss()
        act([hop()])
        busy = true
    }

    private func answer(done: Bool) {
        guard let ask = item else { return }
        guard case .item(let item) = ask else {
            guard case .plant(let p) = ask else { return }
            offered = true
            dismiss()
            if done {
                store.choosePlant = true
                MainWindow.show()
            } else {
                store.keepPlant(p)
                act([hop()])
                busy = true
            }
            return
        }
        if done, case .todo(let t) = item { return store.toggleTodo(t.id) }
        if done, case .task(let t) = item, t.kind == .check { return store.setValue(t.id, day: store.today, 1) }
        // Put off, or waiting for a number: ask again if it is still open then.
        doing.remove(item.id)
        later[item.id] = TimeRange.minutes(Date()) + CatPlan.snooze
        dismiss()
        if done { MainWindow.show() } else { sulk() }
        look()
    }
}

private struct CatBubble: View {
    let name: String
    let action: String, other: String
    let act: () -> Void
    let doing: (() -> Void)?
    let later: () -> Void

    /// As wide as the text, up to where it wraps. The window asks for its size only once, so this can't be left open.
    private var width: CGFloat {
        min(220, ceil((name as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 14, weight: .semibold)]).width) + 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.ink)
                .lineLimit(3).fixedSize(horizontal: false, vertical: true).frame(width: width, alignment: .leading)
            HStack(spacing: 8) {
                button(action, act, fill: .brand, text: .page)
                if let doing { button("Doing", doing, fill: Color.ink.opacity(0.08), text: .ink) }
                button(other, later, fill: Color.ink.opacity(0.08), text: .ink)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.page))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.hairline, lineWidth: 1))
    }

    private func button(_ title: String, _ run: @escaping () -> Void, fill: Color, text: Color) -> some View {
        Button(action: run) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(text).fixedSize()
                .padding(.horizontal, 12).frame(height: 26)
                .background(Capsule().fill(fill)).contentShape(Capsule())
        }.buttonStyle(.plain)
    }
}
