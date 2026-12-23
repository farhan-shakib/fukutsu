import SwiftUI

struct YearView: View {
    @EnvironmentObject private var store: Store
    @State private var back = 0

    var body: some View {
        let span = YearSpan.shown(store.data.settings, today: store.today, back: back)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                PageTitle("Year")
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(span.title).font(.system(size: 14, weight: .medium)).monospacedDigit()
                    if let second = span.second { Text(second).font(.system(size: 11)).foregroundStyle(Color.quiet) }
                }
                arrow("chevron.left", "Later year", off: back == 0) { back -= 1 }
                arrow("chevron.right", "Earlier year", off: back >= 50) { back += 1 }
            }
            .padding(.top, 44).padding(.bottom, 14)
            if store.tasks.isEmpty {
                Text("Add a task to see its year here.").foregroundStyle(Color.quiet)
                Spacer()
            } else {
                HStack(spacing: 14) {
                    key("Done") { $0.fill(Color.quiet) }
                    key("Below target") { $0.fill(Color.quiet.opacity(0.35)) }
                    key("Not done") { $0.fill(Color.hairline) }
                    key("Day off") { $0.stroke(Color.ring.opacity(0.7), lineWidth: 1) }
                }
                .font(.system(size: 11)).foregroundStyle(Color.quiet).padding(.bottom, 6)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 26) {
                        ForEach(store.tasks) { t in
                            YearRow(task: t, span: span, settings: store.data.settings, stats: store.stats, color: store.data.color(t).shade,
                                    tint: store.data.chosenColor(t)?.shade)
                        }
                    }
                    .padding(.top, 12).padding(.bottom, 32)
                }
            }
        }
        .padding(.horizontal, 40)
    }

    private func key(_ name: String, _ draw: (RoundedRectangle) -> some View) -> some View {
        HStack(spacing: 5) {
            draw(RoundedRectangle(cornerRadius: 2)).frame(width: 10, height: 10)
            Text(name)
        }
    }

    private func arrow(_ symbol: String, _ label: String, off: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).foregroundStyle(Color.quiet).frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(off).opacity(off ? 0.35 : 1).help(label).accessibilityLabel(label)
    }
}

struct YearRow: View {
    let task: TaskItem
    let span: YearSpan
    let settings: AppSettings
    let stats: Stats
    let color: Color
    let tint: Color?
    @State private var hovered: String?
    @State private var width: CGFloat = 0

    var body: some View {
        let first = span.first, last = span.last
        let lead = Day.serial(Day.weekStart(Day.key(serial: first)))
        let step = min(16, max(6, width / 54)), size = step - max(1.5, step * 0.18)
        let count = (first...last).filter { task.isDone(Day.key(serial: $0)) }.count
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(task.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).foregroundStyle(tint ?? Color.ink)
                Spacer()
                Text(hovered.map(describe) ?? "\(count) \(count == 1 ? "day" : "days") done")
                    .font(.system(size: 12)).monospacedDigit().foregroundStyle(Color.quiet).lineLimit(1)
            }
            Canvas { g, _ in
                for m in span.months {
                    let s = m.start
                    g.draw(Text(m.label).font(.system(size: 10)).foregroundStyle(Color.quiet),
                           at: CGPoint(x: CGFloat((s - lead) / 7) * step, y: 6), anchor: .leading)
                }
                for s in first...last {
                    let day = Day.key(serial: s), n = s - lead
                    let box = CGRect(x: CGFloat(n / 7) * step, y: 16 + CGFloat(n % 7) * step, width: size, height: size)
                    let shape = Path(roundedRect: box, cornerRadius: 2)
                    if task.isDone(day) { g.fill(shape, with: .color(color)) }
                    else if (task.entries[day] ?? 0) > 0 { g.fill(shape, with: .color(color.opacity(0.35))) }
                    else if day > stats.today || day < task.firstDay { g.fill(shape, with: .color(Color.hairline.opacity(0.45))) }
                    else if stats.isDue(task, on: day) { g.fill(shape, with: .color(Color.hairline)) }
                    else { g.stroke(Path(roundedRect: box.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 2), with: .color(Color.ring.opacity(0.7)), lineWidth: 1) }
                }
            }
            .frame(height: 16 + step * 7)
            .background(GeometryReader { geo in
                Color.clear.onAppear { width = geo.size.width }.onChange(of: geo.size.width) { _, w in width = w }
            })
            .onContinuousHover { phase in
                guard case .active(let p) = phase, p.y >= 16 else { hovered = nil; return }
                let s = lead + Int(p.x / step) * 7 + Int((p.y - 16) / step)
                hovered = (first...last).contains(s) && s <= Day.serial(stats.today) ? Day.key(serial: s) : nil
            }
            .accessibilityElement().accessibilityLabel("\(task.name), \(span.title): \(count) days done")
        }
    }

    private func describe(_ day: String) -> String {
        let what: String = if let p = stats.paused[day], task.entries[day] == nil { p.rawValue }
            else { task.state(day).spoken + (task.kind == .count && task.entries[day] != nil ? task.unit.map { " (\($0))" } ?? "" : "") }
        return "\(settings.dateText(day)): \(what)" + (task.notes?[day].map { ". " + $0 } ?? "")
    }
}
