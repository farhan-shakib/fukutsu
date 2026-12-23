import Foundation

struct Insight: Identifiable, Equatable {
    var id: String
    var symbol: String
    var title: String
    var detail: String
}

/// One finished or running week.
struct Review {
    struct Line: Identifiable {
        var task: TaskItem
        var done: Int
        var asked: Int
        var id: UUID { task.id }
    }
    var start: String
    var rate: Double?
    var before: Double?
    var kept: [Line] = []
    var slipped: [Line] = []
    var adjust = ""
    var notes: [(day: String, task: String, text: String)] = []
}

struct Stats {
    var today: String
    var paused: [String: Pause] = [:]

    // MARK: What a day or week asks for

    /// A day off for this task: paused, skipped, or not one of its weekdays.
    func isRest(_ t: TaskItem, on day: String) -> Bool {
        paused[day] != nil || t.isSkipped(day) || t.weekdays.map { !$0.contains(Day.weekday(day)) } == true
    }

    static func week(of day: String) -> [String] {
        let start = Day.serial(Day.weekStart(day))
        return (0..<7).map { Day.key(serial: start + $0) }
    }

    func doneInWeek(_ t: TaskItem, of day: String) -> Int {
        Self.week(of: day).filter { t.isDone($0) }.count
    }

    /// The weekly goal, lowered in step with the days off that week.
    func weekGoal(_ t: TaskItem, of day: String) -> Int? {
        t.perWeek.map { goal in
            let open = Self.week(of: day).filter { !isRest(t, on: $0) }.count
            return Int((Double(goal * open) / 7).rounded())
        }
    }

    func metWeek(_ t: TaskItem, of day: String) -> Bool {
        weekGoal(t, of: day).map { doneInWeek(t, of: day) >= max(1, $0) } ?? false
    }

    /// Whether a day asks for this task. Rest days don't, nor do the other days
    /// of a week that reached its goal.
    func isDue(_ t: TaskItem, on day: String) -> Bool {
        if t.isDone(day) { return true }
        return day >= t.firstDay && !isRest(t, on: day) && !metWeek(t, of: day)
    }

    // MARK: Streaks

    /// Done days in a row, or good weeks in a row for a weekly goal. Rest days,
    /// an unfinished today and the current week neither add nor break.
    func streaks(_ t: TaskItem) -> (current: Int, best: Int) {
        var run = 0, best = 0
        let last = Day.serial(today)
        if t.perWeek == nil {
            for s in stride(from: Day.serial(t.firstDay), through: last, by: 1) {
                let day = Day.key(serial: s)
                if t.isDone(day) { run += 1; best = max(best, run) }
                else if s != last, !isRest(t, on: day) { run = 0 }
            }
        } else {
            for s in stride(from: Day.serial(Day.weekStart(t.firstDay)), through: last, by: 7) {
                let day = Day.key(serial: s)
                if metWeek(t, of: day) { run += 1; best = max(best, run) }
                else if s + 6 < last, weekGoal(t, of: day) != 0 { run = 0 }
            }
        }
        return (run, best)
    }

    func currentStreak(_ t: TaskItem) -> Int { streaks(t).current }
    func bestStreak(_ t: TaskItem) -> Int { streaks(t).best }

    static func streakText(_ n: Int, _ t: TaskItem) -> String {
        "\(n) \(t.perWeek != nil ? "week" : t.weekdays != nil ? "time" : "day")\(n == 1 ? "" : "s")"
    }

    // MARK: Rates

    /// Done and expected amounts over `days`, newest first and in a row. Today
    /// counts only once done, so a day in progress never lowers a rate. A weekly
    /// goal expects its share of each 7 days, and extra days don't add more.
    func tally(_ tasks: [TaskItem], days: [String]) -> (done: Double, possible: Double) {
        var done = 0.0, possible = 0.0
        for t in tasks {
            let first = t.firstDay
            for start in stride(from: 0, to: days.count, by: 7) {
                let slice = days[start..<min(start + 7, days.count)].filter {
                    $0 >= first && !isRest(t, on: $0) && ($0 < today || ($0 == today && t.isDone($0)))
                }
                let hits = Double(slice.filter { t.isDone($0) }.count)
                let expected = Double(slice.count) * Double(t.perWeek ?? 7) / 7
                done += min(hits, expected)
                possible += expected
            }
        }
        return (done, possible)
    }

    func rate(_ tasks: [TaskItem], days: [String]) -> Double? {
        let r = tally(tasks, days: days)
        return r.possible == 0 ? nil : r.done / r.possible
    }

    /// Finished and asked-for tasks on one day.
    func progress(_ tasks: [TaskItem], on day: String) -> (done: Int, due: Int) {
        (tasks.filter { $0.isDone(day) }.count, tasks.filter { isDue($0, on: day) }.count)
    }

    static func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

    // MARK: Weekly review

    /// The week to look back on: this one on its last day, otherwise the last full one.
    var reviewWeek: String {
        let start = Day.weekStart(today)
        return Day.add(6, to: start) == today ? start : Day.add(-7, to: start)
    }

    func review(_ tasks: [TaskItem], week start: String) -> Review {
        let days = Self.week(of: start)
        var r = Review(start: start)
        r.rate = rate(tasks, days: days.reversed())
        r.before = rate(tasks, days: Self.week(of: Day.add(-7, to: start)).reversed())
        for t in tasks {
            let open = days.filter { $0 >= t.firstDay && !isRest(t, on: $0) && ($0 < today || ($0 == today && t.isDone($0))) }
            // A goal can't ask for more days than the task existed.
            let asked = weekGoal(t, of: start).map { min($0, open.count) } ?? open.count
            let done = t.perWeek == nil ? open.filter { t.isDone($0) }.count : doneInWeek(t, of: start)
            guard asked > 0 else { continue }
            let line = Review.Line(task: t, done: done, asked: asked)
            if done >= asked { r.kept.append(line) } else { r.slipped.append(line) }
            for d in days { if let n = t.notes?[d] { r.notes.append((d, t.name, n)) } }
        }
        r.notes.sort { $0.day < $1.day }
        r.slipped.sort { $0.done * $1.asked < $1.done * $0.asked }
        r.adjust = advice(r, days: days)
        return r
    }

    private func advice(_ r: Review, days: [String]) -> String {
        guard let worst = r.slipped.first else {
            return r.kept.isEmpty ? "" : "Nothing needs changing. Keep the same plan next week."
        }
        let t = worst.task
        let logged = days.compactMap { t.entries[$0] }.filter { $0 > 0 }.sorted()
        if t.kind == .count, logged.count >= 3, let typical = Optional(logged[logged.count / 2]), typical < t.target {
            return "Lower the target for “\(t.name)”. You usually reached \(Number.text(typical)), and it asks for \(Number.text(t.target))."
        }
        if t.reminder == nil { return "Set a reminder for “\(t.name)”. It was done \(worst.done) of \(worst.asked) times." }
        if let goal = t.perWeek, goal > 1 {
            return "Try “\(t.name)” \(max(1, goal - 1))× a week instead of \(goal)×, then build back up."
        }
        if t.perWeek == nil, t.weekdays == nil, worst.done < 5 {
            return "Try “\(t.name)” \(worst.done + 1)× a week instead of every day, then build up."
        }
        return "Try “\(t.name)” at a different time of day. Its reminder may come at a bad moment."
    }

    // MARK: Insights

    func insights(_ tasks: [TaskItem]) -> [Insight] {
        var out: [Insight] = []

        // Streaks that end tonight unless the task gets done.
        let daily = tasks.filter { $0.perWeek == nil }
        let risk = daily.filter { !$0.isDone(today) && isDue($0, on: today) && currentStreak($0) >= 3 }
            .sorted { currentStreak($0) > currentStreak($1) }
        for t in risk.prefix(2) {
            out.append(Insight(id: "risk-\(t.id)", symbol: "flame", title: "Keep “\(t.name)” going",
                detail: "\(Self.streakText(currentStreak(t), t)) in a row so far. Finish it today to extend it."))
        }

        // Weekly goals that need every day left in the week.
        for t in tasks {
            let left = Self.week(of: today).filter { $0 >= today && !isRest(t, on: $0) }.count
            guard let goal = weekGoal(t, of: today), !t.isDone(today), !isRest(t, on: today) else { continue }
            let need = goal - doneInWeek(t, of: today)
            if need > 0, need == left {
                out.append(Insight(id: "week-\(t.id)", symbol: "flame", title: "“\(t.name)” needs today",
                    detail: "\(need) more to reach \(goal) this week, with \(left == 1 ? "only today" : "\(left) days") left."))
            }
        }

        for t in tasks {
            let now = currentStreak(t)
            if now >= (t.perWeek == nil ? 5 : 3), now == bestStreak(t) {
                out.append(Insight(id: "best-\(t.id)", symbol: "trophy", title: "Best streak yet for “\(t.name)”",
                    detail: "\(Self.streakText(now, t)) in a row is your longest run so far."))
            }
        }

        // The last 7 finished days against the 7 before them.
        let recent = Day.recent(7, today: today, offset: 1), before = Day.recent(7, today: today, offset: 8)
        if tally(tasks, days: before).possible >= 5,
           let a = rate(tasks, days: recent), let b = rate(tasks, days: before) {
            let diff = Int(((a - b) * 100).rounded())
            if abs(diff) >= 5 {
                out.append(Insight(id: "trend", symbol: diff > 0 ? "arrow.up.right" : "arrow.down.right",
                    title: diff > 0 ? "You're improving" : "A slower week",
                    detail: "You finished \(Self.percent(a)) of your tasks in the last 7 days, compared with \(Self.percent(b)) the week before."))
            } else {
                out.append(Insight(id: "trend", symbol: "equal", title: "Holding steady",
                    detail: "You finished \(Self.percent(a)) of your tasks in the last 7 days, about the same as the week before."))
            }
        }

        // Weekday pattern over 8 weeks; needs two of each weekday to compare.
        // Weekly goals are left out: they don't ask for a particular day.
        let span = Day.recent(56, today: today, offset: 1)
        let everyDay = daily.filter { $0.weekdays == nil }
        var byDay: [(Int, Double)] = []
        for wd in 1...7 {
            let days = span.filter { Day.weekday($0) == wd }
            let active = days.filter { d in everyDay.contains { $0.firstDay <= d } }
            let sum = days.map { progress(everyDay, on: $0) }.reduce((0, 0)) { ($0.0 + $1.done, $0.1 + $1.due) }
            if active.count >= 2, sum.1 > 0 { byDay.append((wd, Double(sum.0) / Double(sum.1))) }
        }
        if byDay.count == 7, let hi = byDay.max(by: { $0.1 < $1.1 }), let lo = byDay.min(by: { $0.1 < $1.1 }),
           hi.1 - lo.1 >= 0.15 {
            let names = Day.calendar.weekdaySymbols
            out.append(Insight(id: "weekday", symbol: "calendar", title: "\(names[hi.0 - 1]) is your strongest day",
                detail: "You finish \(Self.percent(hi.1)) of tasks on \(names[hi.0 - 1])s and \(Self.percent(lo.1)) on \(names[lo.0 - 1])s."))
        }

        // The task that needs attention most.
        let month = Day.recent(30, today: today, offset: 1)
        let weak = tasks.compactMap { t -> (TaskItem, Double)? in
            guard t.firstDay <= Day.add(-7, to: today) else { return nil }
            return rate([t], days: month).map { (t, $0) }
        }.min { $0.1 < $1.1 }
        if let (t, r) = weak, r < 0.5 {
            let tip = t.reminder == nil ? " A daily reminder might help."
                : t.kind == .count && t.target > 1 ? " A lower target might be easier to keep." : ""
            out.append(Insight(id: "weak-\(t.id)", symbol: "exclamationmark.circle", title: "“\(t.name)” needs attention",
                detail: (t.perWeek == nil ? "Finished on \(Self.percent(r)) of its days in the last month." : "You reached \(Self.percent(r)) of its weekly goal in the last month.") + tip))
        }
        return out
    }
}
