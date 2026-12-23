import SwiftUI

struct ReviewView: View {
    @EnvironmentObject private var store: Store
    @State private var back = 0
    @State private var denied = false

    var body: some View {
        let start = Day.add(-7 * back, to: store.stats.reviewWeek)
        let r = store.stats.review(store.tasks, week: start)
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 6) {
                    PageTitle("Weekly review")
                    Spacer()
                    let a = store.data.settings.dayMonth(start), b = store.data.settings.dayMonth(Day.add(6, to: start))
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(a.main) – \(b.main)")
                        if let x = a.second, let y = b.second { Text("\(x) – \(y)").font(.system(size: 11)) }
                    }
                    .foregroundStyle(Color.quiet)
                    arrow("chevron.left", "Later week", off: back == 0) { back -= 1 }
                    arrow("chevron.right", "Earlier week", off: false) { back += 1 }
                }
                if let rate = r.rate {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Stats.percent(rate)).font(.system(size: 34, weight: .bold))
                        Text("of what you planned" + (r.before.map { b in
                            let d = Int((rate * 100).rounded()) - Int((b * 100).rounded())
                            return d == 0 ? ", the same as the week before" : ", \(abs(d)) \(abs(d) == 1 ? "point" : "points") \(d > 0 ? "up" : "down") from the week before"
                        } ?? "")).foregroundStyle(Color.quiet)
                    }
                    if !r.adjust.isEmpty {
                        part("One thing to adjust") { Text(r.adjust).fixedSize(horizontal: false, vertical: true) }
                    }
                    if !r.kept.isEmpty { part("Went well") { lines(r.kept, "checkmark", .good) } }
                    if !r.slipped.isEmpty { part("Slipped") { lines(r.slipped, "arrow.down", .quiet) } }
                    if !r.notes.isEmpty {
                        part("Your notes") {
                            ForEach(r.notes.indices, id: \.self) { i in
                                let n = r.notes[i]
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(n.text).fixedSize(horizontal: false, vertical: true)
                                    Text("\(n.task), \(store.data.settings.dateText(n.day))").font(.system(size: 11)).foregroundStyle(Color.quiet)
                                }
                            }
                        }
                    }
                } else {
                    Text("There was nothing to review in this week.").foregroundStyle(Color.quiet)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Remind me every \(Day.calendar.weekdaySymbols[Day.lastWeekday - 1]) at \(sixPM)", isOn: Binding(
                        get: { store.data.settings.reviewReminder == true },
                        set: { on in
                            store.arrange { $0.settings.reviewReminder = on ? true : nil }
                            if on { Task { denied = !(await Reminders.requestPermission()) } }
                        })).toggleStyle(.switch).controlSize(.small)
                    if denied {
                        Text("Notifications are off for Fukutsu. Turn them on in System Settings > Notifications.").foregroundStyle(Color.quiet)
                    }
                }
            }
            .font(.system(size: 13))
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 40).padding(.top, 44).padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var sixPM: String {
        Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: Date())?.formatted(date: .omitted, time: .shortened) ?? "18:00"
    }

    private func part(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 14, weight: .bold))
            Rectangle().fill(Color.hairline).frame(height: 1)
            content()
        }
    }

    private func lines(_ items: [Review.Line], _ symbol: String, _ color: Color) -> some View {
        ForEach(items) { l in
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(color).frame(width: 16)
                Text(l.task.name).lineLimit(1).foregroundStyle(store.data.chosenColor(l.task)?.shade ?? Color.ink)
                Spacer()
                Text("\(l.done) of \(l.asked)").monospacedDigit().foregroundStyle(Color.quiet)
            }
        }
    }

    private func arrow(_ symbol: String, _ label: String, off: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).foregroundStyle(Color.quiet).frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(off).opacity(off ? 0.35 : 1).help(label).accessibilityLabel(label)
    }
}
