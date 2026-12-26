import Foundation

extension Timetable.Item {
    var id: UUID {
        switch self {
        case .task(let t): t.id
        case .todo(let t): t.id
        }
    }
    var name: String {
        switch self {
        case .task(let t): t.name
        case .todo(let t): t.name
        }
    }
    /// The moment it is due: its reminder, or the start of its timetable block.
    var dueMinute: Int? {
        switch self {
        case .task(let t): t.reminder.map { $0.hour * 60 + $0.minute } ?? t.time?.start
        case .todo(let t): t.reminder.map { $0.hour * 60 + $0.minute } ?? t.time?.start
        }
    }
    /// The end of its timetable block. A task without one has no deadline, and neither has one that runs past midnight.
    var deadline: Int? {
        let time = switch self {
        case .task(let t): t.time
        case .todo(let t): t.time
        }
        return time.flatMap { $0.end > $0.start ? $0.end : nil }
    }
}

/// What the cat on the screen feels and says, worked out apart from its window.
enum CatPlan {
    enum Mood: Equatable { case asleep, awake, finished }

    static func mood(_ d: AppData, stats: Stats) -> Mood {
        let today = stats.today
        if d.paused[today] != nil { return .asleep }
        let p = stats.progress(d.tasks, on: today)
        let started = d.tasks.contains { ($0.entries[today] ?? 0) > 0 } || d.todos.contains { $0.done == today }
        if p.due == p.done && d.todosDue(today).isEmpty { return started ? .finished : .awake }
        return started ? .awake : .asleep
    }

    /// How long after its moment a task is still worth bringing up, so opening
    /// the app in the evening doesn't bring back the whole day.
    static let window = 60
    static let snooze = 10

    /// Still to do today. Nothing is on a paused day.
    static func open(_ d: AppData, stats: Stats) -> [Timetable.Item] {
        let today = stats.today
        guard d.paused[today] == nil else { return [] }
        return d.tasks.filter { stats.isDue($0, on: today) && !$0.isDone(today) }.map { .task($0) }
            + d.todos.filter { $0.due == today && $0.done == nil }.map { .todo($0) }
    }

    /// Minutes until it reminds again of a task it brought up, and how often it does.
    static let nag = 3.0, nags = 2

    /// What is finished today, and what is left.
    static func tally(_ d: AppData, stats: Stats) -> (done: Int, left: Int) {
        (stats.progress(d.tasks, on: stats.today).done + d.todos.filter { $0.done == stats.today }.count, open(d, stats: stats).count)
    }

    /// How happy a finished task makes it: twice as much when the day is two thirds done.
    static func hops(done: Int, left: Int) -> Int { done * 3 >= (done + left) * 2 ? 2 : 1 }

    /// Open tasks to bring up at `minute` of today, earliest first. `later` holds
    /// the minute a put-off task comes back. One of `doing` comes back only at its deadline.
    static func due(_ d: AppData, stats: Stats, minute: Int, later: [UUID: Int] = [:], doing: Set<UUID> = []) -> [Timetable.Item] {
        open(d, stats: stats).compactMap { item -> (Int, Timetable.Item)? in
            if doing.contains(item.id) { return item.deadline.flatMap { minute >= $0 ? ($0, item) : nil } }
            if let back = later[item.id] { return minute >= back ? (back, item) : nil }
            guard let at = item.dueMinute, minute >= at, minute < at + window else { return nil }
            return (at, item)
        }
        .enumerated().sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }.map(\.element.1)
    }
}
