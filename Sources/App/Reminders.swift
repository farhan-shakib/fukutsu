import UserNotifications

enum Reminders {
    private static var center: UNUserNotificationCenter { .current() }
    private static var pending: Task<Void, Never>?

    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Rebuilds all scheduled reminders.
    @MainActor
    static func sync(_ data: AppData, stats: Stats) {
        guard !Storage.isTestRun else { return }
        let previous = pending
        pending = Task {
            await previous?.value
            let requests = requests(data, stats: stats)
            center.removeAllPendingNotificationRequests()
            for r in requests { try? await center.add(r) }
        }
    }

    static func requests(_ data: AppData, stats: Stats) -> [UNNotificationRequest] {
        var out: [UNNotificationRequest] = []
        for t in data.tasks {
            guard let r = t.reminder else { continue }
            let body = t.perWeek.map { "Your goal is \($0) \($0 == 1 ? "day" : "days") a week." }
                ?? (t.kind == .count && t.target != 1 ? "Today's target is \(Number.text(t.target))\(t.unit.map { " " + $0 } ?? "")." : "Not marked as done yet today.")
            for (n, f) in ReminderPlan.fires(t, stats: stats).enumerated() {
                out.append(request("\(t.id)-\(n)", t.name, body, r, f))
            }
        }
        for t in data.todos where t.done == nil {
            guard let r = t.reminder, let due = t.due, due >= stats.today else { continue }
            out.append(request("\(t.id)", t.name, "Due today.", r, Fire(day: due)))
        }
        if data.settings.reviewReminder == true {
            out.append(request("review", "Your week in review", "See what went well and what to adjust.",
                               ReminderTime(hour: 18, minute: 0), Fire(weekday: Day.lastWeekday)))
        }
        return out
    }

    private static func request(_ id: String, _ title: String, _ body: String, _ r: ReminderTime, _ f: Fire) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var at = DateComponents(hour: r.hour, minute: r.minute)
        at.weekday = f.weekday
        if let day = f.day.flatMap(Day.date) {
            let c = Day.calendar.dateComponents([.year, .month, .day], from: day)
            (at.year, at.month, at.day) = (c.year, c.month, c.day)
        }
        return UNNotificationRequest(identifier: id, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: f.day == nil))
    }
}
