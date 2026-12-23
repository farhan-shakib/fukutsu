import SwiftUI

extension Store {
    /// Everything still open today, as shown in the menu bar.
    var leftToday: Int {
        let p = stats.progress(tasks, on: today)
        return p.due - p.done + data.todosDue(today).count
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let due = store.tasks.filter { store.stats.isDue($0, on: store.today) }
        // Finished ones keep their place, so rows don't move under the pointer.
        let open = Set(store.data.todosDue(store.today).map(\.id))
        let todos = store.data.todos.filter { open.contains($0.id) || $0.done == store.today }
        let left = store.leftToday
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today").font(.system(size: 15, weight: .bold))
                    let dates = store.data.settings.ordered(Day.medium(store.today), store.data.settings.hijri(store.today)?.text)
                    Text(dates.main + (dates.second.map { "  ·  " + $0 } ?? ""))
                        .font(.system(size: 11)).foregroundStyle(Color.quiet).lineLimit(1)
                }
                Spacer()
                Text(left == 0 ? "All done" : "\(left) left").font(.system(size: 12)).foregroundStyle(Color.quiet)
            }
            .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 8)
            Divider()
            if due.isEmpty && todos.isEmpty {
                Text(store.data.paused[store.today] != nil ? "Today is paused." : "Nothing is due today.")
                    .font(.system(size: 13)).foregroundStyle(Color.quiet).padding(14)
            } else {
                // Sized by its rows: a scroll view in a menu bar window has no height of its own.
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        part(nil, due.filter { $0.groupID == nil })
                        ForEach(store.groups) { g in part(g.name, due.filter { $0.groupID == g.id }) }
                        if !todos.isEmpty {
                            heading("One-off tasks")
                            ForEach(todos) { t in
                                row(t.name, t.done == nil ? .blank : .done, .good, tint: nil) { store.toggleTodo(t.id) }
                            }
                        }
                    }.padding(.vertical, 6)
                }
                .frame(height: min(420, height(due, todos.count)))
            }
            Divider()
            HStack {
                Button("Open Fukutsu") {
                    dismiss()
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(Color.quiet).padding(.horizontal, 14).padding(.vertical, 9)
        }
        .foregroundStyle(Color.ink).frame(width: 280)
    }

    private func height(_ due: [TaskItem], _ todos: Int) -> CGFloat {
        let headings = store.groups.filter { g in due.contains { $0.groupID == g.id } }.count + (todos > 0 ? 1 : 0)
        return CGFloat(due.count + todos) * 34 + CGFloat(headings) * 28 + 12
    }

    @ViewBuilder
    private func part(_ title: String?, _ tasks: [TaskItem]) -> some View {
        if !tasks.isEmpty {
            if let title { heading(title) }
            ForEach(tasks) { t in
                let tint = store.data.chosenColor(t)?.shade
                if t.kind == .count {
                    counter(t, tint).contentShape(Rectangle())
                        .contextMenu { Button("Skip Today") { store.skip(t.id, day: store.today) } }
                } else {
                    row(t.name, t.isDone(store.today) ? .done : .blank, store.data.color(t).shade, tint: tint) {
                        store.setValue(t.id, day: store.today, t.isDone(store.today) ? nil : 1)
                    }
                    .contextMenu { Button("Skip Today") { store.skip(t.id, day: store.today) } }
                }
            }
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.quiet).lineLimit(1)
            .padding(.horizontal, 14).frame(height: 28, alignment: .bottomLeading).padding(.bottom, 0)
    }

    private func row(_ name: String, _ state: CellState, _ color: Color, tint: Color?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                CellMark(state: state, size: 18, strong: true, color: color)
                Text(name).font(.system(size: 13)).lineLimit(1).foregroundStyle(state == .done ? Color.quiet : tint ?? Color.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).frame(height: 34).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("\(name), \(state.spoken)")
    }

    private func counter(_ t: TaskItem, _ tint: Color?) -> some View {
        let v = t.entries[store.today] ?? 0
        return HStack(spacing: 8) {
            Text(t.name).font(.system(size: 13)).lineLimit(1).foregroundStyle(tint ?? Color.ink)
            Spacer(minLength: 0)
            step("minus", "Subtract 1 from \(t.name)") { store.setValue(t.id, day: store.today, v <= 1 ? nil : v - 1) }.disabled(v == 0)
            Text("\(Number.text(v))/\(Number.text(t.target))\(t.unit.map { " " + $0 } ?? "")")
                .font(.system(size: 12, weight: t.isDone(store.today) ? .semibold : .regular)).monospacedDigit().lineLimit(1)
                .foregroundStyle(t.isDone(store.today) ? store.data.color(t).shade : Color.quiet)
            step("plus", "Add 1 to \(t.name)") { store.setValue(t.id, day: store.today, v + 1) }
        }
        .padding(.leading, 14).padding(.trailing, 10).frame(height: 34)
    }

    private func step(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(Color.quiet).frame(width: 22, height: 22)
                .background(Circle().fill(Color.primary.opacity(0.07))).contentShape(Circle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}
