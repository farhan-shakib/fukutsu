import Foundation

enum TaskKind: String, Codable, CaseIterable, Identifiable {
    case check, count
    var id: String { rawValue }
}

struct ReminderTime: Codable, Equatable {
    var hour: Int
    var minute: Int
}

enum CellState: Equatable {
    case blank
    case done
    case skipped
    case count(Double, reached: Bool)
}

/// Names are stored in the data file, so keep them stable.
enum TaskColor: String, Codable, CaseIterable, Identifiable {
    case red, orange, gold, green, teal, blue, violet, pink
    var id: String { rawValue }
}

enum Number {
    static func text(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }

    /// What the user typed, with a point or their own decimal separator.
    static func parse(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, let v = Double(t) ?? (try? Double(t, format: .number)), v.isFinite, v >= 0 else { return nil }
        return v
    }
}

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var kind: TaskKind = .check
    /// For count tasks: the number that makes a day "done".
    var target: Double = 1
    /// For count tasks: what is counted, such as "km". Shown under the number.
    var unit: String?
    /// nil follows the group's color.
    var color: TaskColor?
    var reminder: ReminderTime?
    /// Its block on the timetable. Separate from the reminder.
    var time: TimeRange?
    /// Days per week that make a good week. nil means every day.
    var perWeek: Int?
    /// Weekdays that ask for this task, 1 = Sunday. nil means all of them.
    /// Never set together with `perWeek`.
    var weekdays: [Int]?
    /// Day key -> note.
    var notes: [String: String]?
    /// Days this one task was let off. They have no entry.
    var skips: [String]?
    /// The group this task sits in; nil means no group.
    var groupID: UUID?
    /// Day key of creation; days before this don't count against the task.
    var created: String
    /// Day key -> value. Check tasks: 1 = done; older files also hold 0, a cross, which now reads as empty. Count tasks: the number.
    var entries: [String: Double] = [:]

    func isDone(_ day: String) -> Bool {
        guard let v = entries[day] else { return false }
        return kind == .check ? v == 1 : v >= target
    }

    func isSkipped(_ day: String) -> Bool { skips?.contains(day) == true }

    /// A value ends a skip, and nil clears the day.
    mutating func set(_ value: Double?, on day: String) {
        entries[day] = value
        unskip(day)
    }

    mutating func skip(_ day: String) {
        entries[day] = nil
        if !isSkipped(day) { skips = (skips ?? []) + [day] }
    }

    private mutating func unskip(_ day: String) {
        skips?.removeAll { $0 == day }
        if skips?.isEmpty == true { skips = nil }
    }

    func state(_ day: String) -> CellState {
        guard let v = entries[day] else { return isSkipped(day) ? .skipped : .blank }
        switch kind {
        case .check: return v == 1 ? .done : .blank
        case .count: return .count(v, reached: isDone(day))
        }
    }

    /// A click on a cell. Check: empty -> done -> skipped -> empty. Count: +1.
    mutating func tap(_ day: String) {
        switch kind {
        case .check:
            switch state(day) {
            case .done: skip(day)
            case .skipped: set(nil, on: day)
            default: set(1, on: day)
            }
        case .count:
            set((entries[day] ?? 0) + 1, on: day)
        }
    }

    /// First day that counts: creation, or an earlier day the user filled in.
    var firstDay: String { min(created, entries.keys.min() ?? created) }
}

struct TaskGroup: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var collapsed = false
    var color: TaskColor?
}

/// Why a day asks for nothing. Names are stored in the data file.
enum Pause: String, Codable, CaseIterable, Identifiable {
    case sick, travelling, resting
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .sick: "bandage"
        case .travelling: "airplane"
        case .resting: "moon.zzz"
        }
    }
}

/// Something to do once.
struct Todo: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var created: String
    var due: String?
    /// Only used with a due day.
    var reminder: ReminderTime?
    /// Its block on the timetable. Only used with a due day.
    var time: TimeRange?
    /// The day it was finished.
    var done: String?
}

struct AppSettings: Codable, Equatable {
    var backupFolder: String?
    var reviewReminder: Bool?
    var hideMenuBar: Bool?
    /// The cat at the bottom of the screen. false turns it off.
    var showCat: Bool?
    var catIsOn: Bool { showCat != false }
    /// Which one it is: 1 to 7 are cats, 8 is the tiger cub and 9 the lion cub. nil is the first, ginger cat.
    var cat: Int?
    /// The cat doesn't slide when the Mac is tilted, and the sensor for that stays off.
    var noSlide: Bool?
    /// Only read, from when the cherry tree was the one plant.
    var showTree: Bool?
    /// Turns the plants off, on the screen and on Home.
    var hidePlants: Bool?
    /// Leaves the plant out on Home. The one on the screen stays.
    var hideHomePlant: Bool?
    /// Where the plant stands, from 0 at the left edge to 1 at the right.
    var treeAt: Double?
    var hideHijri: Bool?
    /// Shows only the Islamic date. Ignored while that one is hidden.
    var hideGregorian: Bool?
    /// Days added to the Umm al-Qura date; nil uses what is usual for the time zone.
    var hijriOffset: Int?

    /// Shows the Islamic date large and the other one small.
    var hijriFirst: Bool?

    enum Dates: CaseIterable { case hijri, gregorian, both }
    var dates: Dates {
        get { hideHijri == true ? .gregorian : hideGregorian == true ? .hijri : .both }
        set { (hideHijri, hideGregorian) = (newValue == .gregorian ? true : nil, newValue == .hijri ? true : nil) }
    }
    var mainIsHijri: Bool { dates == .hijri || (dates == .both && hijriFirst == true) }

    /// The dates to show, main one first; the second is nil when only one is shown.
    func ordered(_ gregorian: String, _ islamic: String?) -> (main: String, second: String?) {
        guard let islamic else { return (gregorian, nil) }
        if dates == .hijri { return (islamic, nil) }
        return mainIsHijri ? (islamic, gregorian) : (gregorian, islamic)
    }

    /// "Dec 23" and "13 Rajab", main one first.
    func dayMonth(_ day: String) -> (main: String, second: String?) {
        ordered(Day.date(day)?.formatted(.dateTime.day().month(.abbreviated)) ?? day, hijri(day).map { "\($0.day) \($0.monthName)" })
    }

    /// "Wed, 13 Rajab · Dec 23"
    func dateText(_ day: String) -> String {
        let d = dayMonth(day)
        return "\(Day.shortWeekday(day)), \(d.main)" + (d.second.map { " · " + $0 } ?? "")
    }

    func hijri(_ day: String) -> Hijri? {
        hideHijri == true ? nil : Hijri(day, offset: hijriOffset ?? Hijri.usualOffset())
    }
}

/// `tasks` is one flat list. A group's tasks are those with its id, in list order.
struct AppData: Codable, Equatable {
    var tasks: [TaskItem] = []
    var groups: [TaskGroup] = []
    var todos: [Todo] = []
    var paused: [String: Pause] = [:]
    var settings = AppSettings()
    var garden = Garden()

    init(tasks: [TaskItem] = [], groups: [TaskGroup] = []) {
        self.tasks = tasks
        self.groups = groups
    }

    /// Files saved before groups existed have no `groups`.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try c.decode([TaskItem].self, forKey: .tasks)
        groups = try c.decodeIfPresent([TaskGroup].self, forKey: .groups) ?? []
        todos = try c.decodeIfPresent([Todo].self, forKey: .todos) ?? []
        paused = try c.decodeIfPresent([String: Pause].self, forKey: .paused) ?? [:]
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        garden = try c.decodeIfPresent(Garden.self, forKey: .garden) ?? Garden()
        if settings.showTree == true, garden.plants.isEmpty {
            let today = Day.key(Date()), before = GardenPlan.pastDays(self, today: today)
            garden.deploy(.cherry, today: today)
            garden.plants[Plant.cherry.rawValue] = Grown(before: before, bloomed: before >= Plant.cherry.days ? today : nil)
        }
        settings.showTree = nil
        // A task whose group is missing would otherwise never be shown.
        let known = Set(groups.map(\.id))
        for i in tasks.indices where tasks[i].groupID.map({ !known.contains($0) }) == true { tasks[i].groupID = nil }
    }

    /// The plant that is out, unless plants are turned off.
    var plant: Plant? { settings.hidePlants == true ? nil : garden.plant }

    /// The plant that is out has nothing left to grow, and another one could.
    var needsNextPlant: Bool {
        guard let plant, garden[plant].bloomed != nil, garden[plant].kept != true else { return false }
        return Plant.allCases.contains { garden[$0].bloomed == nil }
    }

    /// While they are off the plant rests, so days in between never count.
    mutating func showPlants(_ on: Bool, today: String) {
        guard on != (settings.hidePlants != true) else { return }
        settings.hidePlants = on ? nil : true
        if on, garden.plant != nil { garden.since = today }
    }

    func color(_ t: TaskItem) -> TaskColor {
        chosenColor(t) ?? .green
    }

    /// The color the user picked for the task or its group.
    func chosenColor(_ t: TaskItem) -> TaskColor? {
        t.color ?? groups.first { $0.id == t.groupID }?.color
    }

    /// Unfinished one-off tasks due today or earlier.
    func todosDue(_ today: String) -> [Todo] {
        todos.filter { $0.done == nil && $0.due.map { $0 <= today } == true }.sorted { $0.due! < $1.due! }
    }

    /// Pauses every day from `a` to `b`, or resumes them when `p` is nil.
    mutating func setPause(_ p: Pause?, from a: String, to b: String) {
        let first = Day.serial(min(a, b)), last = min(Day.serial(max(a, b)), first + 365)
        for s in first...last { paused[Day.key(serial: s)] = p }
    }

    func members(_ group: UUID?) -> [TaskItem] { tasks.filter { $0.groupID == group } }

    /// Puts a task in a group, in front of `before`, or last when that is nil.
    mutating func moveTask(_ id: UUID, to group: UUID?, before: UUID?) {
        guard id != before, let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        var t = tasks.remove(at: i)
        t.groupID = group
        tasks.insert(t, at: before.flatMap { b in tasks.firstIndex { $0.id == b } } ?? tasks.endIndex)
    }

    mutating func moveTask(_ id: UUID, after other: UUID) {
        guard id != other, let target = tasks.first(where: { $0.id == other }) else { return }
        let rest = members(target.groupID).filter { $0.id != id }
        let i = rest.firstIndex { $0.id == other }!
        moveTask(id, to: target.groupID, before: i + 1 < rest.count ? rest[i + 1].id : nil)
    }

    mutating func moveGroup(_ id: UUID, before: UUID?) {
        guard id != before, let i = groups.firstIndex(where: { $0.id == id }) else { return }
        let g = groups.remove(at: i)
        groups.insert(g, at: before.flatMap { b in groups.firstIndex { $0.id == b } } ?? groups.endIndex)
    }

    mutating func moveGroup(_ id: UUID, after other: UUID) {
        guard id != other else { return }
        let rest = groups.filter { $0.id != id }
        guard let i = rest.firstIndex(where: { $0.id == other }) else { return }
        moveGroup(id, before: i + 1 < rest.count ? rest[i + 1].id : nil)
    }

    /// Removes the group and keeps its tasks, with no group.
    mutating func deleteGroup(_ id: UUID) {
        groups.removeAll { $0.id == id }
        for i in tasks.indices where tasks[i].groupID == id { tasks[i].groupID = nil }
    }
}

/// Calendar days as "yyyy-MM-dd" keys, which sort chronologically.
enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.locale = .current
        return c
    }

    /// 1 = Sunday ... 7 = Saturday, from the Mac's Language & Region settings.
    static var firstWeekday = Calendar.current.firstWeekday

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return key(c.year!, c.month!, c.day!)
    }

    private static func key(_ y: Int, _ m: Int, _ d: Int) -> String {
        "\(y)-\(m < 10 ? "0" : "")\(m)-\(d < 10 ? "0" : "")\(d)"
    }

    private static func parts(_ key: String) -> (Int, Int, Int)? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? (p[0], p[1], p[2]) : nil
    }

    /// Noon, so daylight-saving changes can't move it to another day.
    static func date(_ key: String) -> Date? {
        parts(key).flatMap { calendar.date(from: DateComponents(year: $0.0, month: $0.1, day: $0.2, hour: 12)) }
    }

    /// Days since 1970-01-01. Plain arithmetic, as streaks walk many days.
    static func serial(_ key: String) -> Int {
        guard let (year, m, d) = parts(key) else { return 0 }
        let y = m <= 2 ? year - 1 : year
        let era = y / 400, yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        return era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468
    }

    static func key(serial: Int) -> String {
        let z = serial + 719468
        let era = z / 146097, doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let m = mp + (mp < 10 ? 3 : -9)
        return key(yoe + era * 400 + (m <= 2 ? 1 : 0), m, doy - (153 * mp + 2) / 5 + 1)
    }

    static func add(_ n: Int, to key: String) -> String { Day.key(serial: serial(key) + n) }

    /// `count` days, newest first, ending `offset` days before `today`.
    static func recent(_ count: Int, today: String, offset: Int = 0) -> [String] {
        let s = serial(today) - offset
        return (0..<max(0, count)).map { key(serial: s - $0) }
    }

    /// 1 = Sunday ... 7 = Saturday
    static func weekday(_ key: String) -> Int { (serial(key) + 4) % 7 + 1 }

    static var lastWeekday: Int { (firstWeekday + 5) % 7 + 1 }

    static func weekStart(_ key: String) -> String {
        add(-((weekday(key) - firstWeekday + 7) % 7), to: key)
    }

    static func medium(_ key: String) -> String {
        date(key)?.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) ?? key
    }

    static func number(_ key: String) -> String { String(Int(key.suffix(2)) ?? 0) }

    static func shortWeekday(_ key: String) -> String {
        calendar.shortWeekdaySymbols[weekday(key) - 1]
    }
}
