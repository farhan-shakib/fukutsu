import Foundation

/// When in the day a task happens, in minutes after midnight. An end at or
/// before the start is on the next day. It never sends a reminder.
struct TimeRange: Codable, Equatable {
    var start: Int
    var end: Int

    static let day = 24 * 60

    var length: Int { end > start ? end - start : end + Self.day - start }
    var endsNextDay: Bool { end <= start && end > 0 }

    /// Moves the whole range, keeping its length.
    mutating func move(to start: Int) {
        let kept = length
        self.start = start
        end = (start + kept) % Self.day
    }

    /// Dragged times land on quarter hours.
    static let step = 15
    static func snap(_ minutes: Double) -> Int { Int((minutes / Double(step)).rounded()) * step }

    /// Dragged up or down within the day it starts on.
    func moved(by minutes: Double) -> TimeRange {
        var next = self
        next.move(to: min(Self.day - Self.step, max(0, Self.snap(Double(start) + minutes))))
        return next
    }

    /// The bottom edge dragged. `nextDay` is the part of a night after midnight;
    /// otherwise the end stays within the day.
    func resized(by minutes: Double, nextDay: Bool) -> TimeRange {
        var next = self
        if nextDay {
            next.end = max(Self.step, min(start - Self.step, Self.snap(Double(end) + minutes)))
        } else {
            next.end = min(Self.day, max(start + Self.step, Self.snap(Double(start + length) + minutes))) % Self.day
        }
        return next
    }

    /// A clock time on a day without clock changes.
    static func date(_ minutes: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: minutes / 60 % 24, minute: minutes % 60)) ?? Date()
    }

    static func minutes(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    static func clock(_ minutes: Int) -> String { date(minutes).formatted(date: .omitted, time: .shortened) }
    var text: String { "\(Self.clock(start)) – \(Self.clock(end))" }
}

/// One day drawn as blocks.
enum Timetable {
    enum Item: Equatable {
        case task(TaskItem)
        case todo(Todo)
    }

    struct Block: Identifiable, Equatable {
        var item: Item
        /// The day it started, which is the day a tick counts for.
        var day: String
        var time: TimeRange
        /// The part inside the shown day.
        var start: Int
        var end: Int
        /// Blocks at the same time sit side by side.
        var column = 0
        var columns = 1

        /// The morning part of something that began the day before.
        var isTail: Bool { start == 0 && time.start != 0 }
        var runsPastMidnight: Bool { !isTail && time.endsNextDay }

        /// The same block with another time, for drawing while it is dragged.
        func at(_ new: TimeRange) -> Block {
            var b = self
            b.time = new
            (b.start, b.end) = isTail ? (0, new.end) : (new.start, min(new.start + new.length, TimeRange.day))
            return b
        }

        var id: String {
            switch item {
            case .task(let t): "\(t.id) \(day)"
            case .todo(let t): "\(t.id) \(day)"
            }
        }
    }

    /// Whether the task belongs on that day at all. Paused and skipped days keep their block.
    static func asks(_ t: TaskItem, on day: String) -> Bool {
        if t.entries[day] != nil { return true }
        return day >= t.firstDay && t.weekdays?.contains(Day.weekday(day)) != false
    }

    /// `shortest` is how many minutes the smallest block takes up when drawn.
    static func blocks(_ data: AppData, on day: String, shortest: Int = 28) -> [Block] {
        var found: [Block] = []
        func add(_ item: Item, _ time: TimeRange, from start: String) {
            if start == day {
                found.append(Block(item: item, day: start, time: time, start: time.start, end: min(time.start + time.length, TimeRange.day)))
            } else if time.endsNextDay {
                found.append(Block(item: item, day: start, time: time, start: 0, end: time.end))
            }
        }
        for start in [Day.add(-1, to: day), day] {
            for t in data.tasks { if let time = t.time, asks(t, on: start) { add(.task(t), time, from: start) } }
            for t in data.todos where t.due == start { if let time = t.time { add(.todo(t), time, from: start) } }
        }
        return arranged(found, shortest: shortest)
    }

    static func withoutTime(_ data: AppData, on day: String) -> [TaskItem] {
        data.tasks.filter { $0.time == nil && asks($0, on: day) }
    }

    private static func arranged(_ blocks: [Block], shortest: Int) -> [Block] {
        var all = blocks.enumerated().sorted { ($0.element.start, -$0.element.end, $0.offset) < ($1.element.start, -$1.element.end, $1.offset) }.map(\.element)
        var ends: [Int] = [], first = 0
        func close(_ last: Int) { for i in first..<last { all[i].columns = ends.count } }
        for i in all.indices {
            if let latest = ends.max(), all[i].start >= latest {
                close(i)
                ends = []
                first = i
            }
            let end = max(all[i].end, all[i].start + shortest)
            if let free = ends.firstIndex(where: { $0 <= all[i].start }) {
                all[i].column = free
                ends[free] = end
            } else {
                all[i].column = ends.count
                ends.append(end)
            }
        }
        close(all.count)
        return all
    }
}
