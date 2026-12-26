import Foundation

/// How far the Mac leans to the right, worked out from which way is down.
struct Tilt {
    /// He starts to slide at this many degrees, and finds his feet again below the second.
    static let least = 8.0, level = 5.0
    /// Evens out knocks and typing, in seconds.
    static let calm = 0.25

    private var angle: Double?
    private var last = 0.0
    private var leaning = false

    /// Degrees to the right, or below 0 to the left; 0 while it is level enough. Takes the pull in g along the
    /// sensor's axes: lying flat is (0, 0, -1), and x goes below 0 when the right side is down.
    mutating func add(x: Double, y: Double, z: Double, at now: Double) -> Double {
        let g = (x * x + y * y + z * z).squareRoot()
        // Shaken or dropped, it says nothing about down.
        guard g > 0.7, g < 1.3 else { return leaning ? angle ?? 0 : 0 }
        let a = asin(max(-1, min(1, -x / g))) * 180 / .pi, passed = now - last
        if let was = angle, passed < 1 { angle = was + (a - was) * (1 - exp(-passed / Self.calm)) } else { angle = a }
        last = now
        leaning = abs(angle!) >= (leaning ? Self.level : Self.least)
        return leaning ? angle! : 0
    }

    /// Whether the sensor has to be on: only while a tilt could make a cat slide that someone sees.
    static func needed(_ s: AppSettings, visible: Bool, asking: Bool, reduceMotion: Bool) -> Bool {
        s.showCat == true && s.noSlide != true && visible && !asking && !reduceMotion
    }

    /// How quickly that speeds him up, in points a second each second.
    static func pull(_ degrees: Double) -> Double { 2400 * sin(degrees * .pi / 180) }
}
