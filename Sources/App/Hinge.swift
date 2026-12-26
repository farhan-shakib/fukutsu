import AppKit
import IOKit.hid

/// Watches the angle of a MacBook's screen. The sensor is open only between `start` and `stop`, and
/// `needed` is asked again before every reading, so it can't stay on by mistake.
@MainActor
final class Hinge {
    /// A quick tilt, in degrees a second.
    var onTilt: ((Double) -> Void)?
    var needed: () -> Bool = { false }
    /// Opens the sensor. Letting go of what it returns closes it.
    var open: () -> (() -> Int?)? = { LidSensor().map { s in { s.angle() } } }

    /// Whether this Mac has the sensor. Only looks for it, without opening it.
    static let exists = LidSensor.find() != nil

    private var read: (() -> Int?)?
    private var tilt = Tilt()
    private var timer: Timer?
    private var last: Int?
    private var moved = Date.distantPast
    /// Readings in a row that failed. After a few it stays off, until it was not needed for a while.
    private var failed = 0
    private static let patience = 3

    var isOn: Bool { read != nil }

    /// Turns the sensor on or off, whichever is right now.
    func check() {
        guard needed() else { failed = 0; return stop() }
        guard read == nil, failed < Self.patience else { return }
        guard let r = open() else { failed = Self.patience; return }
        read = r
        look()
    }

    func stop() {
        timer?.invalidate()
        (timer, read, last, tilt) = (nil, nil, nil, Tilt())
    }

    /// Four times a second, and twenty while the screen moves.
    private func look() {
        guard needed(), let read else { return stop() }
        let now = Date()
        var wait = 0.25
        if let angle = read() {
            failed = 0
            if let last, last != angle { moved = now }
            last = angle
            if now.timeIntervalSince(moved) < 1 { wait = 0.05 }
            if let speed = tilt.add(angle, at: now.timeIntervalSinceReferenceDate) { onTilt?(speed) }
        } else {
            failed += 1
            if failed >= Self.patience { return stop() }
            wait = 1
        }
        // The tilt may have ended it.
        guard self.read != nil else { return }
        let t = Timer(timeInterval: wait, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        t.tolerance = wait / 5
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Whether someone can be looking at this screen, and it is the one with the hinge.
    static func isWatched(_ screen: NSScreen?) -> Bool {
        guard let id = screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              CGDisplayIsBuiltin(id) != 0, CGDisplayIsAsleep(id) == 0,
              let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return session["kCGSSessionOnConsoleKey"] as? Bool != false && session["CGSSessionScreenIsLocked"] as? Bool != true
    }
}

/// The sensor in the lid. Apple doesn't document it: where it is missing or stops answering, there are simply no tilts.
private final class LidSensor {
    private let manager: IOHIDManager, device: IOHIDDevice

    static func find() -> (IOHIDManager, IOHIDDevice)? {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(m, [kIOHIDDeviceUsagePageKey: 0x20, kIOHIDDeviceUsageKey: 0x8a] as CFDictionary)
        return (IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice>)?.first.map { (m, $0) }
    }

    init?() {
        guard let (m, d) = Self.find(), IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return nil }
        (manager, device) = (m, d)
    }

    deinit { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }

    func angle() -> Int? {
        var bytes = [UInt8](repeating: 0, count: 8), count = bytes.count
        guard IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 1, &bytes, &count) == kIOReturnSuccess, count >= 3 else { return nil }
        let a = Int(bytes[2]) << 8 | Int(bytes[1])
        return 0...360 ~= a ? a : nil
    }
}
