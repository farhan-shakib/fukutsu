import Foundation

/// When a task's reminder fires, worked out apart from the notification system.
struct Fire: Equatable {
    /// Set for one single day.
    var day: String?
    /// Set for a weekly repeat. Neither set means every day.
    var weekday: Int?
}

enum ReminderPlan {
    /// Repeats weekly where it can. A weekday with a day to skip ahead (done,
    /// paused, or a weekly goal already reached) gets single days up to one past
    /// the last skip; the next sync turns it back into a repeat.
    static func fires(_ t: TaskItem, stats: Stats) -> [Fire] {
        let today = Day.serial(stats.today)
        let weekEnd = Day.serial(Day.weekStart(stats.today)) + 6
        let met = stats.metWeek(t, of: stats.today)
        func skip(_ s: Int) -> Bool {
            let day = Day.key(serial: s)
            return stats.paused[day] != nil || t.isSkipped(day) || (s == today && t.isDone(day)) || (met && s <= weekEnd)
        }
        var out: [Fire] = []
        for n in 0..<7 {
            let first = today + n, wd = Day.weekday(Day.key(serial: first))
            if t.weekdays?.contains(wd) == false { continue }
            let run = Array(stride(from: first, to: first + 371, by: 7))
            if let last = run.lastIndex(where: skip) {
                let ahead = run[0...min(last + 1, run.count - 1)]
                out += ahead.filter { !skip($0) }.map { Fire(day: Day.key(serial: $0)) }
            } else {
                out.append(Fire(weekday: wd))
            }
        }
        return out.count == 7 && out.allSatisfy { $0.weekday != nil } ? [Fire()] : out
    }
}
