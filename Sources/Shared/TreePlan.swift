import Foundation

/// How old and how far in bloom the cherry tree is, worked out apart from its window.
enum TreePlan {
    /// Days on which something was finished. A missed day adds nothing and takes nothing away.
    static func days(_ d: AppData) -> Int {
        var found = Set(d.todos.compactMap(\.done))
        for t in d.tasks { for day in t.entries.keys where t.isDone(day) { found.insert(day) } }
        return found.count
    }

    /// 0 is a seed and 1 a full tree, after a year of such days.
    static func size(days: Int) -> Double {
        let marks: [(Double, Double)] = [(0, 0.05), (7, 0.15), (30, 0.36), (90, 0.56), (180, 0.78), (365, 1)]
        let n = Double(days)
        for (a, b) in zip(marks, marks.dropFirst()) where n < b.0 {
            return a.1 + (b.1 - a.1) * (n - a.0) / (b.0 - a.0)
        }
        return 1
    }

    /// The part of today that is done. A paused or empty day is half in bloom instead of bare.
    static func bloom(_ d: AppData, stats: Stats) -> Double {
        let today = stats.today
        guard d.paused[today] == nil else { return 0.5 }
        let p = stats.progress(d.tasks, on: today)
        let finished = d.todos.filter { $0.done == today }.count
        let all = p.due + finished + d.todosDue(today).count
        return all == 0 ? 0.5 : Double(p.done + finished) / Double(all)
    }
}
