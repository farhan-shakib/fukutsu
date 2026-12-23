import Charts
import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var store: Store
    @State private var hovered: String?

    private struct Bar: Identifiable { let id: String; let done: Int; let total: Int }

    private var bars: [Bar] {
        Day.recent(30, today: store.today).reversed().map { d in
            let p = store.stats.progress(store.tasks, on: d)
            return Bar(id: d, done: p.done, total: p.due)
        }
    }

    var body: some View {
        if store.tasks.isEmpty {
            ContentUnavailableView("No stats yet", systemImage: "chart.bar", description: Text("Add a task and mark a few days to see your progress."))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    PageTitle("Stats")
                    tiles
                    chart
                    table
                }.padding(.horizontal, 40).padding(.top, 48).padding(.bottom, 32)
            }
        }
    }

    private var tiles: some View {
        let t = store.tasks, today = store.today
        let now = store.stats.progress(t, on: today)
        // A week in a row outranks the days it is made of.
        let top = t.max { a, b in
            store.stats.currentStreak(a) * (a.perWeek == nil ? 1 : 7) < store.stats.currentStreak(b) * (b.perWeek == nil ? 1 : 7)
        }
        func rate(_ n: Int) -> String { store.stats.rate(t, days: Day.recent(n, today: today)).map(Stats.percent) ?? "–" }
        return HStack(alignment: .top, spacing: 32) {
            tile("Done today", "\(now.done) of \(now.due)")
            tile("Last 7 days", rate(7))
            tile("Last 30 days", rate(30))
            tile("Longest running streak", top.map { Stats.streakText(store.stats.currentStreak($0), $0) } ?? "–")
        }
    }

    private func tile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.title.weight(.semibold))
            Text(label).font(.callout).foregroundStyle(Color.quiet)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }

    private var chart: some View {
        let data = bars
        let shown = data.first { $0.id == hovered }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Share of tasks finished each day").font(.headline)
                Spacer()
                Text(shown.map { "\(store.data.settings.dateText($0.id)): \($0.done) of \($0.total) done" } ?? " ")
                    .font(.callout).monospacedDigit().foregroundStyle(Color.quiet)
            }
            Chart(data) { b in
                BarMark(x: .value("Day", b.id), y: .value("Finished", b.total == 0 ? 0 : Double(b.done) / Double(b.total)), width: .ratio(0.7))
                    .cornerRadius(4)
                    .foregroundStyle(Color.brand.opacity(hovered == nil || hovered == b.id ? 1 : 0.45))
                    .accessibilityLabel(label(b.id)).accessibilityValue("\(b.done) of \(b.total) done")
            }
            .chartYScale(domain: 0...1)
            .chartYAxis {
                AxisMarks(values: [0, 0.5, 1]) { v in
                    AxisGridLine().foregroundStyle(Color.hairline)
                    AxisValueLabel { Text(Stats.percent(v.as(Double.self) ?? 0)) }
                }
            }
            .chartXAxis {
                AxisMarks(values: stride(from: 4, to: data.count, by: 7).map { data[$0].id }) { v in
                    AxisValueLabel { Text(label(v.as(String.self) ?? "")) }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { phase in
                        guard case .active(let p) = phase, let plot = proxy.plotFrame else { hovered = nil; return }
                        hovered = proxy.value(atX: p.x - geo[plot].minX, as: String.self)
                    }
                }
            }
            .frame(height: 180)
        }
    }

    private func label(_ day: String) -> String {
        day.isEmpty ? "" : store.data.settings.dayMonth(day).main
    }

    private func amount(_ v: Double, _ t: TaskItem) -> String {
        Number.text(v) + (t.unit.map { " " + $0 } ?? "")
    }

    private var table: some View {
        let month = Day.recent(30, today: store.today)
        return VStack(alignment: .leading, spacing: 10) {
            Text("By task").font(.headline)
            Grid(alignment: .trailing, horizontalSpacing: 28, verticalSpacing: 10) {
                GridRow {
                    Text("Task").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Streak"); Text("Best"); Text("30 days"); Text("Average"); Text("Total")
                }.font(.callout).foregroundStyle(Color.quiet)
                Divider()
                ForEach(store.tasks) { t in
                    let logged = month.compactMap { t.entries[$0] }
                    GridRow {
                        Text(t.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Text(Stats.streakText(store.stats.currentStreak(t), t))
                        Text(Stats.streakText(store.stats.bestStreak(t), t))
                        Text(store.stats.rate([t], days: month).map(Stats.percent) ?? "–")
                        Text(t.kind == .count && !logged.isEmpty
                             ? amount((logged.reduce(0, +) / Double(logged.count) * 10).rounded() / 10, t) : "–")
                        Text(amount(t.entries.values.reduce(0, +), t))
                    }.monospacedDigit()
                }
            }
            Text("Average is per day with a number, over the last 30 days. Total covers all time. Paused days and days a task doesn\u{2019}t ask for aren\u{2019}t counted as missed.")
                .font(.caption).foregroundStyle(Color.quiet)
        }
    }
}

struct InsightsView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let items = store.stats.insights(store.tasks)
        if items.isEmpty {
            ContentUnavailableView("No insights yet", systemImage: "lightbulb",
                description: Text("Keep marking your days. Patterns start to show after about a week."))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PageTitle("Insights").padding(.bottom, 14)
                    ForEach(items) { i in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: i.symbol).font(.title3).foregroundStyle(Color.brand).frame(width: 26)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(i.title).font(.headline)
                                Text(i.detail).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 14).accessibilityElement(children: .combine)
                        if i.id != items.last?.id { Divider() }
                    }
                }
                .frame(maxWidth: 640, alignment: .leading).padding(.horizontal, 40).padding(.top, 48).padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
