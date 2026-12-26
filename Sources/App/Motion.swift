import AppKit
import IOKit.hid

/// Feels how the Mac is tilted. The sensor is on only between `start` and `stop`, and `needed` is asked again
/// at every reading, so it can't stay on by mistake. If Fukutsu crashes, `MotionGuard` turns it off.
@MainActor
final class Motion {
    /// Degrees to the right at every reading, 0 while level.
    var onLean: ((Double) -> Void)?
    var needed: () -> Bool = { false }
    /// Turns the sensor on. Letting go of what it returns turns it off.
    var open: (_ reading: @escaping (Double, Double, Double) -> Void, _ lost: @escaping () -> Void) -> AnyObject? = { MotionSensor(reading: $0, lost: $1) }

    /// Whether this Mac has the sensor. Only looks for it.
    static let exists = MotionSensor.find("AppleSPUHIDDevice") != nil && MotionSensor.find("AppleSPUHIDDriver") != nil

    private var sensor: AnyObject?
    private var tilt = Tilt()
    private var timer: Timer?
    private var heard = Date.distantPast
    /// It fell silent or its guard ended. It stays off until it was not needed for a while.
    private var failed = false
    private static let patience = 3.0

    var isOn: Bool { sensor != nil }

    /// Turns the sensor on or off, whichever is right now.
    func check() {
        guard needed() else { failed = false; return stop() }
        guard sensor == nil, !failed else { return }
        heard = Date()
        sensor = open({ [weak self] in self?.read($0, $1, $2) }, { [weak self] in self?.fail() })
        guard sensor != nil else { failed = true; return }
        let t = Timer(timeInterval: Self.patience, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if !self.needed() { self.stop() } else if Date().timeIntervalSince(self.heard) > Self.patience { self.fail() }
            }
        }
        t.tolerance = 1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        guard sensor != nil else { return }
        timer?.invalidate()
        (timer, sensor, tilt) = (nil, nil, Tilt())
        onLean?(0)
    }

    private func fail() {
        failed = true
        stop()
    }

    private func read(_ x: Double, _ y: Double, _ z: Double) {
        guard sensor != nil else { return }
        guard needed() else { return stop() }
        heard = Date()
        onLean?(tilt.add(x: x, y: y, z: z, at: heard.timeIntervalSinceReferenceDate))
    }

    /// Whether someone can be looking at this screen, and it is the Mac's own.
    static func isWatched(_ screen: NSScreen?) -> Bool {
        guard let id = screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              CGDisplayIsBuiltin(id) != 0, CGDisplayIsAsleep(id) == 0,
              let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        return session["kCGSSessionOnConsoleKey"] as? Bool != false && session["CGSSessionScreenIsLocked"] as? Bool != true
    }
}

/// The motion sensor of Apple silicon MacBooks. Apple doesn't document it: where it is missing or stops answering,
/// the cat simply doesn't slide.
final class MotionSensor {
    /// Microseconds between readings: twenty a second.
    private static let interval = 50_000
    /// Kept while the sensor is on. macOS doesn't tell whether it is.
    private static let note = "motionSensorOn"

    private let device: IOHIDDevice, keeper: MotionGuard
    private let reading: (Double, Double, Double) -> Void
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)

    static func find(_ kind: String) -> io_service_t? {
        var all: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(kind), &all) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(all) }
        while case let s = IOIteratorNext(all), s != 0 {
            if number(s, "PrimaryUsagePage" as CFString) == 0xff00, number(s, "PrimaryUsage" as CFString) == 3 { return s }
            IOObjectRelease(s)
        }
        return nil
    }

    private static func number(_ s: io_service_t, _ key: CFString) -> Int? {
        IORegistryEntryCreateCFProperty(s, key, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Int
    }

    /// The setting is one for the whole Mac, and outlives the app that made it. 0 is off.
    private static func setInterval(_ to: Int) {
        guard let s = find("AppleSPUHIDDriver") else { return }
        defer { IOObjectRelease(s) }
        IORegistryEntrySetCFProperty(s, "ReportInterval" as CFString, to as CFNumber)
    }

    static func turnOff() { setInterval(0) }

    /// Turns off what an earlier run left on, if both it and its guard were killed.
    static func tidy() {
        guard UserDefaults.standard.bool(forKey: note) else { return }
        turnOff()
        UserDefaults.standard.removeObject(forKey: note)
    }

    init?(reading: @escaping (Double, Double, Double) -> Void, lost: @escaping () -> Void) {
        guard let s = Self.find("AppleSPUHIDDevice") else { return nil }
        defer { IOObjectRelease(s) }
        // Without the guard it isn't turned on at all.
        guard let d = IOHIDDeviceCreate(kCFAllocatorDefault, s), IOHIDDeviceOpen(d, 0) == kIOReturnSuccess else { return nil }
        guard let keeper = MotionGuard(lost: lost) else { IOHIDDeviceClose(d, 0); return nil }
        (device, self.keeper, self.reading) = (d, keeper, reading)
        IOHIDDeviceRegisterInputReportCallback(d, buffer, 64, { me, _, _, _, _, r, count in
            guard let me, count >= 18 else { return }
            func axis(_ at: Int) -> Double {
                Double(Int32(bitPattern: (0..<4).reduce(UInt32(0)) { $0 | UInt32(r[at + $1]) << (8 * UInt32($1)) })) / 65536
            }
            Unmanaged<MotionSensor>.fromOpaque(me).takeUnretainedValue().reading(axis(6), axis(10), axis(14))
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceScheduleWithRunLoop(d, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        UserDefaults.standard.set(true, forKey: Self.note)
        Self.setInterval(Self.interval)
    }

    deinit {
        Self.turnOff()
        UserDefaults.standard.removeObject(forKey: Self.note)
        IOHIDDeviceRegisterInputReportCallback(device, buffer, 64, nil, nil)
        IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDDeviceClose(device, 0)
        buffer.deallocate()
        keeper.dismiss()
    }
}

/// A second, tiny process that runs only while the sensor is on. It waits for Fukutsu to end, and turns the sensor
/// off if that happens before it was dismissed: after a crash or a forced quit, nobody else would.
final class MotionGuard {
    private static let flag = "--motion-guard"
    private let process = Process(), pipe = Pipe()

    /// Called first thing in every start of the app. As the guard, it never returns.
    static func runIfAsked() {
        guard CommandLine.arguments.dropFirst().first == flag else { return }
        // Ends when Fukutsu does, whatever the reason.
        if FileHandle.standardInput.readDataToEndOfFile().isEmpty { MotionSensor.turnOff() }
        exit(0)
    }

    init?(lost: @escaping () -> Void) {
        process.executableURL = Bundle.main.executableURL
        process.arguments = [Self.flag]
        process.standardInput = pipe
        // Without it the sensor shouldn't stay on either.
        process.terminationHandler = { _ in DispatchQueue.main.async(execute: lost) }
        // Writing to one that is gone mustn't end the app.
        _ = fcntl(pipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        guard (try? process.run()) != nil else { return nil }
    }

    func dismiss() {
        process.terminationHandler = nil
        try? pipe.fileHandleForWriting.write(contentsOf: Data([1]))
        try? pipe.fileHandleForWriting.close()
    }
}
