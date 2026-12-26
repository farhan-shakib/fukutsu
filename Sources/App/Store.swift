import SwiftUI
import WidgetKit

@MainActor
final class Store: ObservableObject {
    /// Set by the app menu; the window then turns to the About page.
    @Published var showAbout = false
    /// Set to choose a plant; the window then turns to the plants in Settings.
    @Published var choosePlant = false
    /// Goes up with every factory reset; the window then turns to Home.
    @Published private(set) var resets = 0

    @Published private(set) var data = AppData()
    var tasks: [TaskItem] { data.tasks }
    var groups: [TaskGroup] { data.groups }
    var stats: Stats { Stats(today: today, paused: data.paused) }
    @Published private(set) var backupProblem: String?
    @Published private(set) var lastBackup: Date?
    @Published private(set) var today = Day.key(Date())
    @Published var problem: String?
    /// False when stored data couldn't be read or set aside: never write over it.
    private var canSave = true
    private var cat: Cat?
    private var plant: PlantWindow?

    init() {
        do {
            data = try Storage.load() ?? AppData()
        } catch {
            do {
                let kept = try Storage.setAsideUnreadable()
                problem = "Your saved tasks couldn't be read, so the app started empty. The old file is kept at \(kept.path)."
            } catch {
                canSave = false
                problem = "Your saved tasks couldn't be read: \(error.localizedDescription) Changes won't be saved until this is fixed."
            }
        }
        for name in [NSApplication.didResignActiveNotification, NSApplication.willTerminateNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.backUp() }
            }
        }
        backUp()
        GardenPlan.grow(&data, today: today)
        for name in [Notification.Name.NSCalendarDayChanged, NSApplication.didBecomeActiveNotification,
                     .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refreshDay() }
            }
        }
        Reminders.sync(data, stats: stats)
        WidgetCenter.shared.reloadAllTimelines()
        // Their windows need the app to have finished starting.
        DispatchQueue.main.async {
            let plant = PlantWindow(store: self)
            self.plant = plant
            self.cat = Cat(store: self, plant: plant)
        }
    }

    private func refreshDay() {
        let now = Day.key(Date())
        guard now != today else { return }
        backUp()
        today = now
        arrange { GardenPlan.grow(&$0, today: now) }
        Reminders.sync(data, stats: stats)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func changed() {
        var next = data
        GardenPlan.grow(&next, today: today)
        if next != data { data = next }
        guard canSave else { return }
        do {
            try Storage.save(data)
        } catch {
            problem = "Your change couldn't be saved: \(error.localizedDescription)"
        }
        Reminders.sync(data, stats: stats)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func update(_ id: UUID, _ change: (inout TaskItem) -> Void) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        change(&data.tasks[i])
        changed()
    }

    func tap(_ id: UUID, day: String) {
        guard day <= today else { return }
        update(id) { $0.tap(day) }
    }

    func setValue(_ id: UUID, day: String, _ value: Double?) {
        guard day <= today else { return }
        update(id) { $0.set(value.map { max(0, $0) }, on: day) }
    }

    func skip(_ id: UUID, day: String) {
        guard day <= today else { return }
        update(id) { $0.skip(day) }
    }

    /// Only the time changes; lists keep their order.
    func setTime(_ item: Timetable.Item, _ time: TimeRange?) {
        arrange { d in
            switch item {
            case .task(let t): if let i = d.tasks.firstIndex(where: { $0.id == t.id }) { d.tasks[i].time = time }
            case .todo(let t): if let i = d.todos.firstIndex(where: { $0.id == t.id }) { d.todos[i].time = time }
            }
        }
    }

    func saveTask(_ t: TaskItem) {
        if let i = tasks.firstIndex(where: { $0.id == t.id }) { data.tasks[i] = t } else { data.tasks.append(t) }
        changed()
    }

    func delete(_ id: UUID) {
        data.tasks.removeAll { $0.id == id }
        changed()
    }

    func setNote(_ id: UUID, day: String, _ text: String) {
        let note = text.trimmingCharacters(in: .whitespacesAndNewlines)
        arrange { d in
            guard let i = d.tasks.firstIndex(where: { $0.id == id }) else { return }
            var notes = d.tasks[i].notes ?? [:]
            notes[day] = note.isEmpty ? nil : note
            d.tasks[i].notes = notes.isEmpty ? nil : notes
        }
    }

    // MARK: One-off tasks

    func saveTodo(_ t: Todo) {
        arrange { d in
            if let i = d.todos.firstIndex(where: { $0.id == t.id }) { d.todos[i] = t } else { d.todos.append(t) }
        }
    }

    func toggleTodo(_ id: UUID) {
        arrange { [today] d in
            guard let i = d.todos.firstIndex(where: { $0.id == id }) else { return }
            d.todos[i].done = d.todos[i].done == nil ? today : nil
        }
    }

    func deleteTodo(_ id: UUID) { arrange { $0.todos.removeAll { $0.id == id } } }

    /// The plant in full bloom that waits for the next one.
    var spentPlant: Plant? { data.needsNextPlant ? data.plant : nil }

    /// It stays out, and nobody asks again.
    func keepPlant(_ p: Plant) {
        arrange { if $0.garden[p].bloomed != nil { $0.garden.plants[p.rawValue]?.kept = true } }
    }

    // MARK: Backup

    func backUp() {
        guard canSave, let path = data.settings.backupFolder else { return }
        do {
            try Backup.write(data, to: URL(fileURLWithPath: path), day: today)
            lastBackup = Date()
            backupProblem = nil
        } catch {
            backupProblem = "The last backup didn't work: \(error.localizedDescription)"
        }
    }

    /// Replaces everything except the settings. The current file is copied first.
    func restore(from url: URL) {
        do {
            var next = try JSONDecoder().decode(AppData.self, from: Data(contentsOf: url))
            try Storage.keepCopy(before: "restore")
            next.settings = data.settings
            next.garden.keep(data.garden)
            data = next
            canSave = true
            changed()
        } catch {
            problem = "That backup couldn't be restored, so nothing was changed. \(error.localizedDescription)"
        }
    }

    /// Back to how Fukutsu was when it was new. The current file is copied first, and backups are left alone.
    func reset() {
        do {
            try Storage.keepCopy(before: "reset")
        } catch {
            problem = "Fukutsu couldn't be reset, so nothing was changed. \(error.localizedDescription)"
            return
        }
        data = AppData()
        (canSave, lastBackup, backupProblem) = (true, nil, nil)
        changed()
        for key in ["hideSidebar", "timetableWholeDay"] { UserDefaults.standard.removeObject(forKey: key) }
        LoginItem.turnOff()
        resets += 1
    }

    /// Any change to the data. Nothing is written when nothing changed.
    func arrange(_ change: (inout AppData) -> Void) {
        var next = data
        change(&next)
        guard next != data else { return }
        data = next
        changed()
    }

    /// One step up or down inside the task's own group.
    func move(_ id: UUID, by step: Int) {
        guard let t = tasks.first(where: { $0.id == id }) else { return }
        let row = data.members(t.groupID)
        guard let i = row.firstIndex(where: { $0.id == id }), row.indices.contains(i + step) else { return }
        arrange { step < 0 ? $0.moveTask(id, to: t.groupID, before: row[i + step].id) : $0.moveTask(id, after: row[i + step].id) }
    }

    func saveGroup(_ g: TaskGroup) {
        arrange { d in
            if let i = d.groups.firstIndex(where: { $0.id == g.id }) { d.groups[i] = g } else { d.groups.append(g) }
        }
    }

    /// todogrid://tap?task=<id>&day=<yyyy-MM-dd>, sent by the widget.
    func open(_ url: URL) {
        guard url.scheme == "todogrid", url.host == "tap",
              let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let id = q.first(where: { $0.name == "task" })?.value.flatMap(UUID.init(uuidString:)),
              let day = q.first(where: { $0.name == "day" })?.value,
              Day.recent(31, today: today).contains(day) else { return }
        tap(id, day: day)
    }
}
