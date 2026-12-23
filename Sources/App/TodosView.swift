import SwiftUI

struct TodosView: View {
    @EnvironmentObject private var store: Store
    @Binding var editing: Editing?
    @State private var typed = ""

    var body: some View {
        let today = store.today, open = store.data.todos.filter { $0.done == nil }
        let dated = open.filter { $0.due != nil }.sorted { $0.due! < $1.due! }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageTitle("One-off tasks").padding(.bottom, 16)
                HStack(spacing: 10) {
                    Image(systemName: "plus").foregroundStyle(Color.brand).frame(width: 20)
                    TextField("Add a one-off task", text: $typed).textFieldStyle(.plain).onSubmit(add)
                }
                .font(.system(size: 14)).frame(height: 40)
                Rectangle().fill(Color.hairline).frame(height: 1)
                if open.isEmpty {
                    Text("Nothing waiting. Finished tasks stay here until the end of the day.")
                        .foregroundStyle(Color.quiet).padding(.top, 16)
                }
                section("Overdue", dated.filter { $0.due! < today })
                section("Today", dated.filter { $0.due! == today })
                section("Upcoming", dated.filter { $0.due! > today })
                section("No date", open.filter { $0.due == nil })
                section("Done today", store.data.todos.filter { $0.done == today })
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 40).padding(.top, 48).padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func add() {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        store.saveTodo(Todo(name: name, created: store.today))
        typed = ""
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [Todo]) -> some View {
        if !items.isEmpty {
            Text(title).font(.system(size: 14, weight: .bold)).padding(.top, 24).padding(.bottom, 8)
            Rectangle().fill(Color.hairline).frame(height: 1)
            ForEach(items) { t in
                TodoRow(todo: t) { editing = .todo(t) }
                Rectangle().fill(Color.hairline).frame(height: 1)
            }
        }
    }
}

struct TodoRow: View {
    @EnvironmentObject private var store: Store
    let todo: Todo
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button { withAnimation(.easeOut(duration: 0.18)) { store.toggleTodo(todo.id) } } label: {
                CellMark(state: todo.done == nil ? .blank : .done, strong: true, color: todo.done == nil ? .quiet : .good)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain).accessibilityLabel(todo.done == nil ? "Finish \(todo.name)" : "Reopen \(todo.name)")
            Button(action: edit) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(todo.name).font(.system(size: 14)).strikethrough(todo.done != nil)
                        .foregroundStyle(todo.done == nil ? Color.ink : Color.quiet).lineLimit(2)
                    if todo.done == nil, let due = todo.due {
                        HStack(spacing: 4) {
                            Image(systemName: todo.reminder == nil ? "calendar" : "alarm").font(.system(size: 10))
                            Text(due == store.today ? "Today" : store.data.settings.dateText(due)).font(.system(size: 11))
                        }
                        .foregroundStyle(due < store.today ? Color.brand : due == store.today ? Color.good : Color.quiet)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        .contextMenu {
            Button("Edit…", action: edit)
            Button("Delete", role: .destructive) { store.deleteTodo(todo.id) }
        }
    }
}

struct TodoEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var todo: Todo
    @State private var hasDue: Bool
    @State private var due: Date
    @State private var remind: Bool
    @State private var time: Date
    @State private var denied = false

    init(todo: Todo) {
        _todo = State(initialValue: todo)
        _hasDue = State(initialValue: todo.due != nil)
        _due = State(initialValue: todo.due.flatMap(Day.date) ?? Date())
        _remind = State(initialValue: todo.reminder != nil)
        let r = todo.reminder ?? ReminderTime(hour: 9, minute: 0)
        _time = State(initialValue: Calendar.current.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: Date()) ?? Date())
    }

    var body: some View {
        let isNew = !store.data.todos.contains { $0.id == todo.id }
        let name = todo.name.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(spacing: 0) {
            Form {
                TextField("Name", text: $todo.name, prompt: Text("Call the dentist"))
                Toggle("Due date", isOn: $hasDue)
                if hasDue {
                    DatePicker("Day", selection: $due, displayedComponents: .date)
                    if store.data.settings.hideHijri != true {
                        LabeledContent("Date") { Text(store.data.settings.dateText(Day.key(due))) }
                    }
                    TimeRangeFields(time: $todo.time)
                    Toggle("Reminder", isOn: $remind)
                    if remind { DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute) }
                    if remind && denied {
                        Text("Notifications are off for Fukutsu. Turn them on in System Settings > Notifications.")
                            .font(.callout).foregroundStyle(Color.quiet)
                    }
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(isNew ? "Add task" : "Save") {
                    todo.name = name
                    todo.due = hasDue ? Day.key(due) : nil
                    if !hasDue { todo.time = nil }
                    let c = Calendar.current.dateComponents([.hour, .minute], from: time)
                    todo.reminder = hasDue && remind ? ReminderTime(hour: c.hour ?? 9, minute: c.minute ?? 0) : nil
                    store.saveTodo(todo)
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).disabled(name.isEmpty)
            }.padding()
        }
        .frame(width: 400, height: 430).tint(.brand)
        .onChange(of: remind) { _, on in
            guard on else { return }
            Task { denied = !(await Reminders.requestPermission()) }
        }
    }
}
