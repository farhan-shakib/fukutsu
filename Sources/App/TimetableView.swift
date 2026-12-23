import SwiftUI
import UniformTypeIdentifiers

struct TimetableView: View {
    @EnvironmentObject private var store: Store
    @Binding var editing: Editing?
    /// Days from today.
    @State private var ahead = 0
    @AppStorage("timetableWholeDay") private var wholeDay = true
    /// The block being dragged and the time it would get.
    @State private var drag: (id: String, time: TimeRange)?
    /// A task without a time being dragged in, and where it would start.
    @State private var incoming: TaskItem?
    @State private var landing: Int?
    private let gutter: CGFloat = 62

    var body: some View {
        let day = Day.add(ahead, to: store.today)
        let loose = Timetable.withoutTime(store.data, on: day)
        VStack(alignment: .leading, spacing: 0) {
            header(day).padding(.horizontal, 40).padding(.top, 48)
            if !loose.isEmpty { chips(loose).padding(.top, 14) }
            Rectangle().fill(Color.hairline).frame(height: 1).padding(.top, 14)
            GeometryReader { space in
                // The whole day fits the window, down to the smallest readable size.
                let hour = wholeDay ? max(22, (space.size.height - 24) / 24) : 60
                ScrollViewReader { scroll in
                    ScrollView {
                        timeline(day, hour: hour, smallest: wholeDay ? 22 : 28)
                            .padding(.leading, 28).padding(.trailing, 40).padding(.vertical, 12).id("top")
                    }
                    .onAppear { toNow(scroll) }
                    .onChange(of: wholeDay) { _, _ in DispatchQueue.main.async { toNow(scroll) } }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func toNow(_ scroll: ScrollViewProxy) {
        let hour = TimeRange.minutes(Date()) / 60 - 2
        if wholeDay || hour <= 0 { scroll.scrollTo("top", anchor: .top) } else { scroll.scrollTo(hour, anchor: .top) }
    }

    private func header(_ day: String) -> some View {
        HStack(spacing: 6) {
            PageTitle("Timetable")
            Picker("Zoom", selection: $wholeDay) {
                Text("Detailed").tag(false)
                Text("Whole day").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize().padding(.leading, 12)
            Spacer()
            let date = store.data.settings.dayMonth(day)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Day.shortWeekday(day)), \(date.main)").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(ahead == 0 ? Color.brand : Color.ink)
                if let second = date.second { Text(second).font(.system(size: 11)).foregroundStyle(Color.quiet) }
            }
            .padding(.trailing, 6)
            arrow("chevron.left", "Previous day") { ahead -= 1 }
            Button("Today") { ahead = 0 }.buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(Color.quiet).disabled(ahead == 0)
            arrow("chevron.right", "Next day") { ahead += 1 }
        }
    }

    private func arrow(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).foregroundStyle(Color.quiet).frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    /// Tasks for the day that have no time yet; a click opens the editor to set one.
    private func chips(_ tasks: [TaskItem]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("No time set").font(.system(size: 12)).foregroundStyle(Color.quiet)
                ForEach(tasks) { t in
                    // Not a Button: those don't start a drag.
                    HStack(spacing: 6) {
                        Circle().fill(store.data.color(t).shade).frame(width: 7, height: 7)
                        Text(t.name).font(.system(size: 12)).lineLimit(1)
                    }
                    .padding(.horizontal, 10).frame(height: 26)
                    .overlay(Capsule().strokeBorder(Color.hairline)).contentShape(Capsule())
                    .onTapGesture { editing = .task(t) }
                    .onDrag {
                        incoming = t
                        return NSItemProvider(object: t.name as NSString)
                    }
                    .help("Drag onto the day, or click to set a time")
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                    .accessibilityAction { editing = .task(t) }
                }
            }
            .padding(.horizontal, 40)
        }
    }

    private func timeline(_ day: String, hour: CGFloat, smallest: CGFloat) -> some View {
        let blocks = Timetable.blocks(store.data, on: day, shortest: Int((smallest / hour * 60).rounded(.up)))
        return ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(0..<24, id: \.self) { h in
                    HStack(alignment: .top, spacing: 8) {
                        Text(TimeRange.date(h * 60).formatted(.dateTime.hour())).font(.system(size: 11)).monospacedDigit()
                            .foregroundStyle(Color.quiet).frame(width: gutter - 8, alignment: .trailing).offset(y: -7)
                        Rectangle().fill(Color.hairline).frame(height: 1)
                    }
                    .frame(height: hour, alignment: .top).id(h)
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                let start = min(47, max(0, Int(tap.location.y / hour * 2))) * 30
                editing = .task(TaskItem(name: "", time: TimeRange(start: start, end: (start + 60) % TimeRange.day), created: store.today))
            })
            .help("Click an empty time to add a task there")
            GeometryReader { g in
                let width = g.size.width - gutter
                // Behind the blocks, so it never looks like a crossed-out name; the dot stays in front.
                if day == store.today { nowMark(hour, width: width + 4) { Rectangle().frame(height: 1.5) } }
                ForEach(blocks) { block in
                    let dragged = drag?.id == block.id
                    let b = dragged ? block.at(drag!.time) : block
                    let w = width / CGFloat(b.columns)
                    BlockView(block: b, height: max(smallest, CGFloat(b.end - b.start) / 60 * hour) - 2, editing: $editing,
                              move: { drag = (block.id, block.time.moved(by: $0 / hour * 60)) },
                              resize: { drag = (block.id, block.time.resized(by: $0 / hour * 60, nextDay: block.isTail)) },
                              drop: { drop(block) })
                        .frame(width: max(0, w - 4))
                        .offset(x: gutter + w * CGFloat(b.column), y: CGFloat(b.start) / 60 * hour + 1)
                        .shadow(color: .black.opacity(dragged ? 0.2 : 0), radius: 6, y: 2)
                        .zIndex(dragged ? 1 : 0)
                }
                if day == store.today { nowMark(hour, width: 8) { Circle() } }
                if let landing, let t = incoming {
                    let time = Self.newTime(landing), color = store.data.color(t).shade
                    Text("\(t.name)  \(time.text)").font(.system(size: 12, weight: .medium)).lineLimit(1).padding(.leading, 10)
                        .frame(width: max(0, width - 4), height: max(smallest, CGFloat(min(60, TimeRange.day - landing)) / 60 * hour) - 2, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 5).fill(color.opacity(0.14)))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                        .offset(x: gutter, y: CGFloat(landing) / 60 * hour + 1).allowsHitTesting(false)
                }
            }
        }
        .frame(height: hour * 24)
        .coordinateSpace(name: BlockView.space)
        .onDrop(of: [.text], delegate: TimeDrop(active: incoming != nil) { y in
            landing = y.map { min(TimeRange.day - TimeRange.step, max(0, TimeRange.snap($0 / hour * 60))) }
        } drop: {
            if let t = incoming, let landing { withAnimation(.easeOut(duration: 0.18)) { store.setTime(.task(t), Self.newTime(landing)) } }
            incoming = nil
            landing = nil
        })
    }

    private static func newTime(_ start: Int) -> TimeRange { TimeRange(start: start, end: min(start + 60, TimeRange.day) % TimeRange.day) }

    private func drop(_ block: Timetable.Block) {
        guard let new = drag?.time else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            store.setTime(block.item, new)
            drag = nil
        }
    }

    private func nowMark(_ hour: CGFloat, width: CGFloat, @ViewBuilder _ shape: @escaping () -> some View) -> some View {
        TimelineView(.everyMinute) { t in
            shape().foregroundStyle(Color.brand).frame(width: width, height: 8)
                .offset(x: gutter - 4, y: CGFloat(TimeRange.minutes(t.date)) / 60 * hour - 4)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct TimeDrop: DropDelegate {
    let active: Bool
    /// The height inside the day, or nil once the drag leaves.
    let over: (CGFloat?) -> Void
    let drop: () -> Void

    func validateDrop(info: DropInfo) -> Bool { active }
    func dropEntered(info: DropInfo) { over(info.location.y) }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        over(info.location.y)
        return DropProposal(operation: .move)
    }
    func dropExited(info: DropInfo) { over(nil) }
    func performDrop(info: DropInfo) -> Bool {
        over(info.location.y)
        drop()
        return true
    }
}

private struct BlockView: View {
    /// The day itself, which stays put while a block moves.
    static let space = "timetable"
    @EnvironmentObject private var store: Store
    let block: Timetable.Block
    let height: CGFloat
    @Binding var editing: Editing?
    /// How far the block, or its bottom edge, has been dragged, in points.
    let move: (CGFloat) -> Void
    let resize: (CGFloat) -> Void
    let drop: () -> Void

    private func dragging(_ change: @escaping (CGFloat) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.space))
            .onChanged { change($0.translation.height) }
            .onEnded { _ in drop() }
    }

    var body: some View {
        switch block.item {
        case .task(let t):
            let rest = store.stats.isRest(t, on: block.day)
            card(t.name, store.data.color(t).shade, done: t.isDone(block.day), off: rest) { editing = .task(t) } mark: {
                CellButton(task: t, day: block.day, isToday: true, color: store.data.color(t).shade, rest: rest)
                    .frame(width: t.kind == .count ? 52 : 34, height: min(height, 40))
                    .disabled(block.day > store.today)
            }
        case .todo(let t):
            card(t.name, .quiet, done: t.done != nil, off: false) { editing = .todo(t) } mark: {
                Button { store.toggleTodo(t.id) } label: {
                    CellMark(state: t.done == nil ? .blank : .done, strong: true, color: .quiet)
                        .frame(width: 34, height: min(height, 40)).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(t.done == nil ? "Finish \(t.name)" : "Reopen \(t.name)")
            }
        }
    }

    private func card(_ name: String, _ color: Color, done: Bool, off: Bool, edit: @escaping () -> Void,
                      @ViewBuilder mark: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 2) {
            // The lowest blocks are shorter than a full-size mark.
            mark().scaleEffect(height < 26 ? 0.8 : 1)
            Button(action: edit) {
                let title = Text(name).font(.system(size: 13, weight: .semibold)).foregroundStyle(done || off ? Color.quiet : Color.ink)
                let time = Text(block.time.text).font(.system(size: 11)).monospacedDigit().foregroundStyle(Color.quiet)
                Group {
                    if height < 40 {
                        HStack(spacing: 8) { title.layoutPriority(1); time }.frame(height: height)
                    } else {
                        VStack(alignment: .leading, spacing: 2) { title; time }.padding(.top, 5)
                    }
                }
                .lineLimit(1).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(Rectangle())
            }
            .buttonStyle(.plain).help("\(name)\n\(block.time.text)")
            .contextMenu {
                Button("Edit…", action: edit)
                Button("Remove Time") { store.setTime(block.item, nil) }
            }
        }
        .padding(.leading, 4)
        .frame(height: height)
        .background {
            ZStack {
                Color.page
                color.opacity(off ? 0.05 : 0.14)
            }
        }
        .overlay(alignment: .leading) { Rectangle().fill(color.opacity(off ? 0.4 : 1)).frame(width: 3) }
        .clipShape(RoundedRectangle(cornerRadius: 5))
        // The morning part of a night only changes its end; the start is on the day before.
        .highPriorityGesture(dragging(move), including: block.isTail ? .subviews : .all)
        .overlay(alignment: .bottom) {
            if !block.runsPastMidnight {
                Color.clear.frame(height: 6).contentShape(Rectangle()).gesture(dragging(resize))
                    .onContinuousHover { if case .active = $0 { NSCursor.resizeUpDown.set() } else { NSCursor.arrow.set() } }
            }
        }
    }
}

/// The time rows in the task editors.
struct TimeRangeFields: View {
    @Binding var time: TimeRange?

    var body: some View {
        Toggle("Time of day", isOn: Binding(get: { time != nil }, set: { time = $0 ? TimeRange(start: 9 * 60, end: 10 * 60) : nil }))
        if let now = time {
            DatePicker("From", selection: Binding(get: { TimeRange.date(now.start) }, set: { time?.move(to: TimeRange.minutes($0)) }),
                       displayedComponents: .hourAndMinute)
            DatePicker(now.endsNextDay ? "To (next day)" : "To",
                       selection: Binding(get: { TimeRange.date(now.end) }, set: { time?.end = TimeRange.minutes($0) }),
                       displayedComponents: .hourAndMinute)
        }
    }
}
