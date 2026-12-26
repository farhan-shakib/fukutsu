import Foundation

/// Tells a quick tilt of the screen from an adjustment, by the angles of its hinge over time.
struct Tilt {
    /// This many degrees within this many seconds make the cat slide.
    static let least = 6, window = 0.5
    /// Below this the lid is all but shut, and nobody sees the screen.
    static let shut = 20

    private var seen: [(at: Double, angle: Int)] = []

    /// The speed in degrees a second once a tilt is quick enough: above 0 when it goes back, below when it comes forward.
    mutating func add(_ angle: Int, at now: Double) -> Double? {
        // After sleep, or with the lid shut, it starts over.
        if angle < Self.shut { seen = []; return nil }
        if let last = seen.last, now - last.at > 1 { seen = [] }
        seen.append((now, angle))
        seen.removeAll { now - $0.at > Self.window }
        guard let first = seen.first, now > first.at, abs(angle - first.angle) >= Self.least else { return nil }
        // What comes after counts as another push.
        seen = [(now, angle)]
        return Double(angle - first.angle) / (now - first.at)
    }

    /// Whether the sensor has to be on: only while a tilt could make a cat slide that someone sees.
    static func needed(_ s: AppSettings, visible: Bool, asking: Bool, reduceMotion: Bool) -> Bool {
        s.showCat == true && s.noSlide != true && visible && !asking && !reduceMotion
    }

    /// How fast that makes the cat slide, in points a second. Above 0 is to the right.
    static func push(_ speed: Double) -> Double {
        let p = min(900, max(280, abs(speed) * 14))
        return speed < 0 ? -p : p
    }
}
