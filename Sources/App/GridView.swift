import SwiftUI
import UniformTypeIdentifiers

enum DragItem: Equatable {
    case task(UUID)
    case group(UUID)
}

/// Where a drop would land, and where its marker is drawn.
enum DropSpot: Equatable {
    case beforeTask(UUID), afterTask(UUID)
    case topOf(UUID)      // first in a group
    case endOf(UUID?)     // last in a group, or last without a group
    case beforeGroup(UUID), afterGroup(UUID)
}

struct RowDrop: DropDelegate {
    let resolve: (CGPoint) -> DropSpot?
    @Binding var spot: DropSpot?
    let drop: (DropSpot) -> Void

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let next = resolve(info.location)
        if spot != next { spot = next }
        return DropProposal(operation: next == nil ? .forbidden : .move)
    }
    func dropExited(info: DropInfo) { spot = nil }
    func performDrop(info: DropInfo) -> Bool {
        let target = resolve(info.location)
        spot = nil
        if let target { drop(target) }
        return target != nil
    }
}

struct GridView: View {
    @EnvironmentObject private var store: Store
    /// Shows one group; nil shows everything.
    let only: UUID?
    @Binding var editing: Editing?
    @State private var offset = 0
    @State private var deleting: TaskItem?
    @State private var dragging: DragItem?
    @State private var spot: DropSpot?

    private let nameWidth: CGFloat = 250, cell: CGFloat = 48, margin: CGFloat = 40

    var body: some View {
        GeometryReader { geo in
            let count = max(3, Int((geo.size.width - nameWidth - margin * 2) / cell))
            let days = Day.recent(count, today: store.today, offset: offset)
            VStack(alignment: .leading, spacing: 0) {
                header(days, count: count)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if only == nil { section(nil, days) }
                        ForEach(store.groups.filter { only == nil || $0.id == only }) { section($0, days) }
                        if only == nil {
                            addButton("Add group") { editing = .group(TaskGroup(name: "")) }.padding(.top, 18)
                        }
                    }
                    // The last rows can be scrolled clear of the plant.
                    .padding(.bottom, showsPlant ? PlantRing.height + 40 : 32)
                }
            }
            .padding(.horizontal, margin)
            .background(Color.page.onTapGesture { CellButton.endEntry() })
            .overlay(alignment: .bottomTrailing) { if showsPlant { PlantRing().padding(.trailing, 24).padding(.bottom, 20) } }
        }
        .confirmationDialog("Delete “\(deleting?.name ?? "")”?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { t in
            Button("Delete", role: .destructive) { store.delete(t.id) }
        } message: { _ in Text("Its whole history is deleted too. This can't be undone.") }
    }

    private var showsPlant: Bool { only == nil && store.data.settings.hidePlants != true && store.data.settings.hideHomePlant != true }

    // MARK: Header

    private func header(_ days: [String], count: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                PageTitle(store.groups.first { $0.id == only }?.name ?? "Home").lineLimit(1)
                Spacer()
                if offset > 0 {
                    Button("Today") { offset = 0 }.buttonStyle(.plain).foregroundStyle(Color.brand).padding(.trailing, 6)
                }
                VStack(alignment: .trailing, spacing: 2) {
                    let dates = store.data.settings.ordered(range(days), hijriRange(days))
                    Text(dates.main)
                    if let second = dates.second { Text(second).font(.system(size: 11)) }
                }
                .foregroundStyle(Color.quiet)
                arrow("chevron.left", "Newer days", off: offset == 0) { offset = max(0, offset - count) }
                arrow("chevron.right", "Older days", off: false) { offset += count }
            }
            .font(.system(size: 13))
            .padding(.top, 44).padding(.bottom, 20)
            HStack(spacing: 0) {
                Color.clear.frame(width: nameWidth, height: 1)
                ForEach(days, id: \.self) { d in
                    let isToday = d == store.today
                    DayHeader(day: d, isToday: isToday) { editing = .pause(d) }.frame(width: cell)
                }
            }
            .padding(.bottom, 10)
            line
        }
    }

    private var line: some View { Rectangle().fill(Color.hairline).frame(height: 1) }

    private func arrow(_ symbol: String, _ label: String, off: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).foregroundStyle(Color.quiet).frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(off).opacity(off ? 0.35 : 1).help(label).accessibilityLabel(label)
    }

    private func hijriRange(_ days: [String]) -> String? {
        guard let a = days.last.flatMap(store.data.settings.hijri), let b = days.first.flatMap(store.data.settings.hijri) else { return nil }
        return Hijri.range(from: a, to: b)
    }

    private func range(_ days: [String]) -> String {
        guard let a = days.last.flatMap(Day.date), let b = days.first.flatMap(Day.date) else { return "" }
        let f = Date.FormatStyle().month(.wide).year()
        return a.formatted(f) == b.formatted(f) ? b.formatted(f)
            : "\(a.formatted(.dateTime.month(.abbreviated).year())) – \(b.formatted(.dateTime.month(.abbreviated).year()))"
    }

    // MARK: Sections

    @ViewBuilder
    private func section(_ g: TaskGroup?, _ days: [String]) -> some View {
        let members = store.data.members(g?.id)
        let open = only != nil || g?.collapsed != true
        VStack(alignment: .leading, spacing: 0) {
            if let g { groupRow(g, members, days, open: open) }
            if open {
                ForEach(members) { t in taskRow(t, days) }
                addButton("Add task", indent: indent(g?.id)) {
                    var t = TaskItem(name: "", created: store.today)
                    t.groupID = g?.id
                    editing = .task(t)
                }
                .overlay(alignment: .top) { marker(spot == .endOf(g?.id)) }
                .onDrop(of: [.text], delegate: rowDrop { _ in
                    if case .group(let id) = dragging { return aroundGroup(id, g?.id) }
                    return .endOf(g?.id)
                })
            }
        }
        .overlay(alignment: .bottom) { marker(g.map { spot == .afterGroup($0.id) } ?? false) }
    }

    private func groupRow(_ g: TaskGroup, _ members: [TaskItem], _ days: [String], open: Bool) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                if only == nil {
                    Button { var c = g; c.collapsed.toggle(); store.saveGroup(c) } label: {
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.quiet)
                            .rotationEffect(.degrees(open ? 0 : -90)).frame(width: 20, height: 28).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel(open ? "Collapse \(g.name)" : "Expand \(g.name)")
                }
                Text(g.name).font(.system(size: 14, weight: .bold)).lineLimit(1).foregroundStyle(g.color?.shade ?? Color.ink)
                Spacer(minLength: 4)
            }
            .frame(width: nameWidth, height: 40).contentShape(Rectangle())
            .onDrag { begin(.group(g.id), g.id) }
            .contextMenu {
                Button("Edit…") { editing = .group(g) }
                Button("Move Up") { step(g.id, -1) }.disabled(store.groups.first?.id == g.id)
                Button("Move Down") { step(g.id, 1) }.disabled(store.groups.last?.id == g.id)
                Divider()
                Button("Delete Group, Keep Tasks") { store.arrange { $0.deleteGroup(g.id) } }
            }
            ForEach(days, id: \.self) { d in
                progress(g, members, d).frame(width: cell, height: 40)
            }
        }
        .padding(.top, 18)
        .background(RoundedRectangle(cornerRadius: 7).fill(spot == .topOf(g.id) ? Color.selection : .clear).padding(.top, 18))
        .overlay(alignment: .top) { marker(spot == .beforeGroup(g.id)).padding(.top, 10) }
        .overlay(alignment: .bottom) { line }
        .onDrop(of: [.text], delegate: rowDrop { _ in
            if case .group(let id) = dragging { return id == g.id || only != nil ? nil : .beforeGroup(g.id) }
            return .topOf(g.id)
        })
    }

    @ViewBuilder
    private func progress(_ g: TaskGroup, _ members: [TaskItem], _ d: String) -> some View {
        let p = store.stats.progress(members, on: d)
        Group {
            if p.due == 0 { Color.clear }
            else if p.done == p.due { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle((g.color ?? .green).shade) }
            else { Text("\(p.done)/\(p.due)").font(.system(size: 12)).monospacedDigit().foregroundStyle(Color.quiet) }
        }
        .accessibilityLabel("\(g.name), \(Day.shortWeekday(d)) \(Day.number(d)), \(p.done) of \(p.due) done")
    }

    // MARK: Tasks

    /// Lines subtasks up with their group's name.
    private func indent(_ group: UUID?) -> CGFloat { group != nil && only == nil ? 28 : 0 }

    private func taskRow(_ t: TaskItem, _ days: [String]) -> some View {
        HStack(spacing: 0) {
            TaskName(task: t, stats: store.stats, tint: store.data.chosenColor(t)?.shade)
                .padding(.leading, indent(t.groupID))
                .frame(width: nameWidth, height: 52).contentShape(Rectangle())
                .onTapGesture { editing = .task(t) }
                .onDrag { begin(.task(t.id), t.id) }
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                .accessibilityAction { editing = .task(t) }
                .contextMenu { taskMenu(t) }
            ForEach(days, id: \.self) { d in
                CellButton(task: t, day: d, isToday: d == store.today, color: store.data.color(t).shade,
                           rest: store.stats.isRest(t, on: d)).frame(width: cell, height: 52)
            }
        }
        .overlay(alignment: .bottom) { line }
        .overlay(alignment: .top) { marker(spot == .beforeTask(t.id)) }
        .overlay(alignment: .bottom) { marker(spot == .afterTask(t.id)) }
        .onDrop(of: [.text], delegate: rowDrop { p in
            switch dragging {
            case .group(let id): return aroundGroup(id, t.groupID)
            case .task(let id): return id == t.id ? nil : p.y < 26 ? .beforeTask(t.id) : .afterTask(t.id)
            case nil: return nil
            }
        })
    }

    @ViewBuilder
    private func taskMenu(_ t: TaskItem) -> some View {
        let row = store.data.members(t.groupID)
        Button("Edit…") { editing = .task(t) }
        Button("Move Up") { store.move(t.id, by: -1) }.disabled(row.first?.id == t.id)
        Button("Move Down") { store.move(t.id, by: 1) }.disabled(row.last?.id == t.id)
        Menu("Move to Group") {
            Button("None") { store.arrange { $0.moveTask(t.id, to: nil, before: nil) } }.disabled(t.groupID == nil)
            ForEach(store.groups) { g in
                Button(g.name) { store.arrange { $0.moveTask(t.id, to: g.id, before: nil) } }.disabled(t.groupID == g.id)
            }
        }
        Divider()
        Button("Delete…", role: .destructive) { deleting = t }
    }

    private func addButton(_ title: String, indent: CGFloat = 0, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus").foregroundStyle(Color.brand)
                Text(title).foregroundStyle(Color.quiet)
                Spacer()
            }
            .font(.system(size: 13)).padding(.leading, indent).frame(height: 38).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    // MARK: Dragging

    private func marker(_ on: Bool) -> some View {
        Capsule().fill(Color.brand).frame(height: 2).opacity(on ? 1 : 0).allowsHitTesting(false)
    }

    private func begin(_ item: DragItem, _ id: UUID) -> NSItemProvider {
        dragging = item
        return NSItemProvider(object: id.uuidString as NSString)
    }

    /// Dropping a group on another group's rows puts it after that group;
    /// on the rows without a group, before the first one.
    private func aroundGroup(_ dragged: UUID, _ over: UUID?) -> DropSpot? {
        guard only == nil else { return nil }
        if let over { return over == dragged ? nil : .afterGroup(over) }
        guard let first = store.groups.first, first.id != dragged else { return nil }
        return .beforeGroup(first.id)
    }

    private func step(_ id: UUID, _ by: Int) {
        guard let i = store.groups.firstIndex(where: { $0.id == id }), store.groups.indices.contains(i + by) else { return }
        let other = store.groups[i + by].id
        store.arrange { by < 0 ? $0.moveGroup(id, before: other) : $0.moveGroup(id, after: other) }
    }

    private func rowDrop(_ resolve: @escaping (CGPoint) -> DropSpot?) -> RowDrop {
        RowDrop(resolve: { dragging == nil ? nil : resolve($0) }, spot: $spot) { target in
            let item = dragging
            dragging = nil
            withAnimation(.easeOut(duration: 0.18)) {
                store.arrange { d in
                    switch (item, target) {
                    case (.task(let id), .beforeTask(let o)):
                        d.moveTask(id, to: d.tasks.first { $0.id == o }?.groupID, before: o)
                    case (.task(let id), .afterTask(let o)): d.moveTask(id, after: o)
                    case (.task(let id), .topOf(let g)):
                        d.moveTask(id, to: g, before: d.members(g).first { $0.id != id }?.id)
                    case (.task(let id), .endOf(let g)): d.moveTask(id, to: g, before: nil)
                    case (.group(let id), .beforeGroup(let o)): d.moveGroup(id, before: o)
                    case (.group(let id), .afterGroup(let o)): d.moveGroup(id, after: o)
                    default: break
                    }
                }
            }
        }
    }
}

struct TaskName: View {
    let task: TaskItem
    let stats: Stats
    let tint: Color?
    @State private var hovering = false

    var body: some View {
        let streak = stats.currentStreak(task)
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 4) {
                Text(task.name).font(.system(size: 14)).lineLimit(1).truncationMode(.tail)
                    .foregroundStyle(tint ?? Color.ink)
                if task.reminder != nil || task.perWeek != nil || task.weekdays != nil || streak > 1 {
                    HStack(spacing: 9) {
                        if let r = task.reminder { meta("alarm", time(r)).foregroundStyle(Color.good) }
                        if let days = task.weekdays { meta("calendar", weekdayText(days)) }
                        if let goal = stats.weekGoal(task, of: stats.today) {
                            meta("repeat", "\(stats.doneInWeek(task, of: stats.today))/\(goal) this week")
                        }
                        if streak > 1 { meta("flame", Stats.streakText(streak, task)) }
                    }
                    .foregroundStyle(Color.quiet)
                }
            }
            Spacer(minLength: 4)
            Image(systemName: "line.3.horizontal").font(.system(size: 11)).foregroundStyle(Color.quiet)
                .opacity(hovering ? 1 : 0).padding(.trailing, 12).accessibilityHidden(true)
        }
        .onHover { hovering = $0 }
        .help("\(task.name)\nClick to edit, drag to move")
    }

    private func meta(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 10))
            Text(text).font(.system(size: 11)).monospacedDigit().lineLimit(1).fixedSize()
        }
    }

    private func weekdayText(_ days: [Int]) -> String {
        let order = days.sorted { ($0 - Day.firstWeekday + 7) % 7 < ($1 - Day.firstWeekday + 7) % 7 }
        let names = days.count > 3 ? Day.calendar.veryShortWeekdaySymbols : Day.calendar.shortWeekdaySymbols
        return order.map { names[$0 - 1] }.joined(separator: days.count > 3 ? " " : ", ")
    }

    private func time(_ r: ReminderTime) -> String {
        Calendar.current.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: Date())?
            .formatted(date: .omitted, time: .shortened) ?? ""
    }
}

struct CellButton: View {
    @EnvironmentObject private var store: Store
    let task: TaskItem
    let day: String
    let isToday: Bool
    let color: Color
    let rest: Bool
    @State private var noting = false
    @State private var note = ""
    @State private var hovering = false
    @State private var entering = false
    @State private var typed = ""
    @FocusState private var focused: Bool

    /// Takes focus from an open entry, which saves it.
    static func endEntry() { NSApp.keyWindow?.makeFirstResponder(nil) }

    var body: some View {
        Group {
            if entering { entry } else { mark }
        }
        .contextMenu {
            if task.kind == .check {
                Button("Done") { store.setValue(task.id, day: day, 1) }.disabled(task.isDone(day))
            } else {
                Button("Add 1") { store.setValue(task.id, day: day, (task.entries[day] ?? 0) + 1) }
                Button("Subtract 1") { store.setValue(task.id, day: day, (task.entries[day] ?? 0) - 1) }
                    .disabled((task.entries[day] ?? 0) == 0)
            }
            Button("Skip") { store.skip(task.id, day: day) }.disabled(task.isSkipped(day))
            Button(task.notes?[day] == nil ? "Add Note…" : "Edit Note…") { note = task.notes?[day] ?? ""; noting = true }
            Divider()
            Button("Clear") { store.setValue(task.id, day: day, nil) }.disabled(task.entries[day] == nil && !task.isSkipped(day))
        }
        .overlay(alignment: .topTrailing) {
            if task.notes?[day] != nil {
                Circle().fill(Color.quiet).frame(width: 5, height: 5).padding(6).allowsHitTesting(false)
            }
        }
        .help(task.notes?[day] ?? "")
        .popover(isPresented: $noting) {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(task.name), \(store.data.settings.dateText(day))").font(.system(size: 13, weight: .semibold))
                TextField("Note", text: $note, prompt: Text("What happened?"), axis: .vertical)
                    .lineLimit(2...5).textFieldStyle(.roundedBorder).onSubmit(saveNote)
                HStack {
                    Spacer()
                    Button("Save", action: saveNote).buttonStyle(.borderedProminent)
                }
            }
            .padding(14).frame(width: 260).tint(.brand)
        }
    }

    private var mark: some View {
        Button {
            Self.endEntry()
            if task.kind == .count { begin() } else { store.tap(task.id, day: day) }
        } label: {
            CellMark(state: task.state(day), strong: (isToday && !rest) || hovering, color: color, unit: task.unit, rest: rest)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 7).fill(hovering ? Color.primary.opacity(0.06) : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).padding(4)
        .onHover { hovering = $0 }
        .accessibilityLabel("\(task.name), \(Day.shortWeekday(day)) \(Day.number(day)), \(task.state(day).spoken)\(task.unit.map { " " + $0 } ?? "")\(task.notes?[day].map { ", note: " + $0 } ?? "")")
    }

    private func saveNote() {
        store.setNote(task.id, day: day, note)
        noting = false
    }

    /// Return or clicking elsewhere saves, Escape cancels, empty clears the day.
    private var entry: some View {
        TextField("", text: $typed)
            .textFieldStyle(.plain).multilineTextAlignment(.center)
            .font(.system(size: 14, weight: .semibold)).monospacedDigit()
            .focused($focused)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.page))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(color, lineWidth: 1.5))
            .padding(.horizontal, 3)
            // Next turn: focus set while the field is still being added is dropped.
            .onAppear { DispatchQueue.main.async { focused = true } }
            .onSubmit(commit)
            .onExitCommand { entering = false }
            .onChange(of: focused) { _, on in if !on { commit() } }
            .onDisappear(perform: commit)
            .accessibilityLabel("\(task.name), \(Day.shortWeekday(day)) \(Day.number(day))\(task.unit.map { ", " + $0 } ?? "")")
    }

    private func begin() {
        typed = task.entries[day].map { $0.formatted(.number.grouping(.never).precision(.fractionLength(0...6))) } ?? ""
        entering = true
    }

    private func commit() {
        guard entering else { return }
        entering = false
        if typed.trimmingCharacters(in: .whitespaces).isEmpty {
            if task.entries[day] != nil { store.setValue(task.id, day: day, nil) }
        } else if let n = Number.parse(typed), n != task.entries[day] {
            store.setValue(task.id, day: day, n)
        }
    }
}

/// A day's weekday and number. Clicking it pauses the day.
struct DayHeader: View {
    @EnvironmentObject private var store: Store
    let day: String
    let isToday: Bool
    let pauseSeveral: () -> Void
    @State private var open = false
    @State private var hovering = false

    var body: some View {
        let pause = store.data.paused[day]
        let hijri = store.data.settings.hijri(day)
        let dates = store.data.settings.ordered(Day.number(day), hijri.map { "\($0.day)" })
        let spoken = store.data.settings.ordered(Day.medium(day), hijri?.text)
        Button { open = true } label: {
            VStack(spacing: 3) {
                Text(Day.shortWeekday(day)).font(.system(size: 11))
                Text(dates.main).font(.system(size: 14, weight: isToday ? .bold : .medium)).monospacedDigit()
                if let second = dates.second {
                    Text(second).font(.system(size: 10)).monospacedDigit().opacity(0.85)
                }
                Image(systemName: pause?.symbol ?? "pause").font(.system(size: 9)).frame(height: 10)
                    .opacity(pause != nil ? 1 : hovering ? 0.6 : 0)
            }
            .foregroundStyle(isToday ? Color.brand : Color.quiet)
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }
        .help((hijri.map { $0.text + "\n" } ?? "") + (pause.map { "\($0.rawValue.capitalized). Click to change." } ?? "Click to pause this day"))
        .accessibilityLabel("\(spoken.main)\(spoken.second.map { ", " + $0 } ?? "")\(pause.map { ", " + $0.rawValue } ?? "")")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Pause \(store.data.settings.dateText(day))").fixedSize(horizontal: false, vertical: true).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 8).padding(.bottom, 4)
                ForEach(Pause.allCases) { p in
                    row(p.rawValue.capitalized, p.symbol, on: pause == p) { set(p) }
                }
                if pause != nil { row("Resume this day", "play", on: false) { set(nil) } }
                Divider().padding(.vertical, 4)
                row("Several days…", "calendar", on: false) { open = false; pauseSeveral() }
            }
            .padding(10).frame(width: 230)
        }
    }

    private func set(_ p: Pause?) {
        store.arrange { $0.setPause(p, from: day, to: day) }
        open = false
    }

    private func row(_ name: String, _ symbol: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(Color.quiet)
                Text(name).foregroundStyle(on ? Color.brand : Color.ink)
                Spacer()
                if on { Image(systemName: "checkmark").foregroundStyle(Color.brand) }
            }
            .font(.system(size: 13)).padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct PauseEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var pause: Pause? = .travelling
    @State private var from: Date
    @State private var to: Date

    init(day: String) {
        let d = Day.date(day) ?? Date()
        _from = State(initialValue: d)
        _to = State(initialValue: d)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    Picker("Reason", selection: $pause) {
                        ForEach(Pause.allCases) { Text($0.rawValue.capitalized).tag(Pause?.some($0)) }
                        Text("Not paused").tag(Pause?.none)
                    }
                    DatePicker("From", selection: $from, displayedComponents: .date)
                    DatePicker("To", selection: $to, in: from..., displayedComponents: .date)
                    if store.data.settings.hideHijri != true {
                        LabeledContent("Dates") {
                            Text("\(store.data.settings.dateText(Day.key(from)))\n\(store.data.settings.dateText(Day.key(max(from, to))))")
                                .multilineTextAlignment(.trailing)
                        }
                    }
                } footer: {
                    Text("Paused days don't break streaks, count as missed or send reminders.").foregroundStyle(Color.quiet)
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(pause == nil ? "Resume days" : "Pause days") {
                    store.arrange { $0.setPause(pause, from: Day.key(from), to: Day.key(max(from, to))) }
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }.padding()
        }
        .frame(width: 400, height: 350).tint(.brand)
        .onChange(of: from) { _, f in if to < f { to = f } }
    }
}
