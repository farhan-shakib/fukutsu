import SwiftUI

struct TaskEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var task: TaskItem
    @State private var remind: Bool
    @State private var time: Date
    @State private var denied = false
    private let isNew: Bool

    init(task: TaskItem) {
        _task = State(initialValue: task)
        isNew = task.name.isEmpty
        _remind = State(initialValue: task.reminder != nil)
        let r = task.reminder ?? ReminderTime(hour: 20, minute: 0)
        _time = State(initialValue: Calendar.current.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: Date()) ?? Date())
    }

    /// 0 every day, -1 chosen weekdays, otherwise times a week.
    private var often: Binding<Int> {
        Binding(get: { task.weekdays != nil ? -1 : task.perWeek ?? 0 }, set: { n in
            task.perWeek = n > 0 ? n : nil
            task.weekdays = n == -1 ? [Day.weekday(store.today)] : nil
        })
    }

    private var name: String { task.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Name", text: $task.name, prompt: Text("Read, Drink water, Walk"))
                Picker("Track with", selection: $task.kind) {
                    Text("Tick").tag(TaskKind.check)
                    Text("A number").tag(TaskKind.count)
                }
                .disabled(!task.entries.isEmpty)
                .help(task.entries.isEmpty ? "" : "This can't change once the task has history.")
                if task.kind == .count {
                    TextField("Daily target", value: $task.target, format: .number)
                    TextField("Unit", text: Binding(get: { task.unit ?? "" }, set: { task.unit = $0 }), prompt: Text("glasses, km, pages"))
                }
                Picker("How often", selection: often) {
                    Text("Every day").tag(0)
                    Text("Specific weekdays").tag(-1)
                    ForEach(1..<7) { n in Text(n == 1 ? "Once a week" : "\(n) times a week").tag(n) }
                }
                if task.weekdays != nil {
                    LabeledContent("On") { WeekdayChoice(days: $task.weekdays) }
                }
                Picker("Group", selection: $task.groupID) {
                    Text("None").tag(UUID?.none)
                    ForEach(store.groups) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                LabeledContent("Color") {
                    ColorChoice(color: $task.color, automatic: store.groups.first { $0.id == task.groupID }?.color ?? .green,
                                automaticName: task.groupID == nil ? "Default" : "Same as group")
                }
                TimeRangeFields(time: $task.time)
                Toggle("Reminder", isOn: $remind)
                if remind {
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    if denied {
                        Text("Notifications are off for Fukutsu. Turn them on in System Settings > Notifications.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(isNew ? "Add task" : "Save", action: save).keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).disabled(name.isEmpty)
            }.padding()
        }
        .frame(width: 430, height: 500)
        .tint(.brand)
        .onChange(of: remind) { _, on in
            guard on else { return }
            Task { denied = !(await Reminders.requestPermission()) }
        }
    }

    private func save() {
        // Marks made meanwhile, for example from the widget, are kept.
        if let live = store.tasks.first(where: { $0.id == task.id }) {
            task.entries = live.entries
            task.notes = live.notes
            task.skips = live.skips
        }
        if let d = task.weekdays, d.isEmpty || d.count == 7 { task.weekdays = nil }
        task.name = name
        task.target = task.kind == .count ? (task.target > 0 ? task.target : 1) : 1
        let unit = (task.unit ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        task.unit = task.kind == .count && !unit.isEmpty ? unit : nil
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        task.reminder = remind ? ReminderTime(hour: c.hour ?? 20, minute: c.minute ?? 0) : nil
        store.saveTask(task)
        dismiss()
    }
}

struct WeekdayChoice: View {
    @Binding var days: [Int]?

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<7, id: \.self) { n in
                let wd = (Day.firstWeekday - 1 + n) % 7 + 1
                let on = days?.contains(wd) == true
                Button {
                    var next = Set(days ?? [])
                    if on { next.remove(wd) } else { next.insert(wd) }
                    days = next.sorted()
                } label: {
                    Text(Day.calendar.veryShortWeekdaySymbols[wd - 1]).font(.system(size: 12, weight: .medium))
                        .foregroundStyle(on ? Color.white : Color.quiet).frame(width: 26, height: 26)
                        .background(Circle().fill(on ? Color.brand : Color.hairline)).contentShape(Circle())
                }
                .buttonStyle(.plain).help(Day.calendar.weekdaySymbols[wd - 1])
                .accessibilityLabel(Day.calendar.weekdaySymbols[wd - 1]).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// A row of swatches. The first, dashed one means no color of its own.
struct ColorChoice: View {
    @Binding var color: TaskColor?
    let automatic: TaskColor
    let automaticName: String

    var body: some View {
        HStack(spacing: 5) {
            swatch(nil, automaticName) {
                Circle().strokeBorder(automatic.shade, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
            }
            ForEach(TaskColor.allCases) { c in
                swatch(c, c.rawValue.capitalized) { Circle().fill(c.shade) }
            }
        }
    }

    private func swatch(_ value: TaskColor?, _ name: String, @ViewBuilder _ dot: () -> some View) -> some View {
        Button { color = value } label: {
            dot().frame(width: 16, height: 16).padding(3)
                .overlay(Circle().strokeBorder(color == value ? Color.ink : .clear, lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain).help(name).accessibilityLabel(name)
        .accessibilityAddTraits(color == value ? .isSelected : [])
    }
}

struct GroupEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var group: TaskGroup

    private var name: String { group.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let isNew = !store.groups.contains { $0.id == group.id }
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add group" : "Edit group").font(.system(size: 16, weight: .bold))
            TextField("Name", text: $group.name, prompt: Text("After Fajr")).textFieldStyle(.roundedBorder)
            HStack {
                Text("Color")
                Spacer()
                ColorChoice(color: $group.color, automatic: .green, automaticName: "Default")
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(isNew ? "Add group" : "Save") {
                    group.name = name
                    store.saveGroup(group)
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).disabled(name.isEmpty)
            }
        }
        .padding(20).frame(width: 340).tint(.brand)
    }
}
