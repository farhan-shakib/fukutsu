import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationWillFinishLaunching(_ n: Notification) { UNUserNotificationCenter.current().delegate = self }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    /// The cat counts as a visible window, so a click in the Dock wouldn't open the main one by itself.
    @MainActor func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard !MainWindow.isShown, MainWindow.open != nil else { return true }
        MainWindow.show()
        return false
    }
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .sound] }
}

@main
enum Start {
    static func main() {
        MotionGuard.runIfAsked()
        ToDoApp.main()
    }
}

struct ToDoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = Store()

    var body: some Scene {
        Window("Fukutsu", id: "main") {
            RootView().environmentObject(store).tint(.brand)
                .onOpenURL { store.open($0) }
                .frame(minWidth: 780, minHeight: 440)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 720)
        .commands { AboutCommand(store: store) }

        MenuBarExtra(isInserted: Binding(get: { store.data.settings.hideMenuBar != true },
                                         set: { on in store.arrange { $0.settings.hideMenuBar = on ? nil : true } })) {
            MenuBarView().environmentObject(store).tint(.brand)
        } label: {
            let left = store.leftToday
            Image(nsImage: Logo.menuBar)
            if left > 0 { Text("\(left)") }
        }
        .menuBarExtraStyle(.window)
    }
}

enum Page: Hashable {
    case home, timetable, todos, year, stats, review, insights, settings, about
    case group(UUID)
}

/// What the sheet is editing.
enum Editing: Identifiable {
    private static let pauseID = UUID()
    case task(TaskItem)
    case group(TaskGroup)
    case todo(Todo)
    case pause(String)
    var id: UUID {
        switch self {
        case .task(let t): t.id
        case .group(let g): g.id
        case .todo(let t): t.id
        case .pause: Self.pauseID
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @State private var page = Page.home
    @State private var editing: Editing?
    @State private var settingsTab = SettingsView.Tab.general
    @State private var toPlants = false
    @State private var visit = 0
    @AppStorage("hideSidebar") private var hideSidebar = false
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 0) {
            // Kept in place while hidden, so its keyboard shortcuts still work.
            Sidebar(page: $page, editing: $editing).frame(width: 230)
                .frame(width: hideSidebar ? 0 : 230, alignment: .trailing).clipped()
                .allowsHitTesting(!hideSidebar).accessibilityHidden(hideSidebar)
            Group {
                switch page {
                case .home: GridView(only: nil, editing: $editing)
                case .group(let id): GridView(only: id, editing: $editing).id(id)
                case .timetable: TimetableView(editing: $editing)
                case .todos: TodosView(editing: $editing)
                case .year: YearView()
                case .review: ReviewView()
                case .settings: SettingsView(tab: $settingsTab, toPlants: toPlants).id(visit)
                case .about: AboutView()
                case .stats: StatsView()
                case .insights: InsightsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.page)
        }
        .overlay(alignment: .topLeading) {
            Button { withAnimation(.easeOut(duration: 0.2)) { hideSidebar.toggle() } } label: {
                Image(systemName: "sidebar.left").font(.system(size: 14)).foregroundStyle(Color.quiet)
                    .frame(width: 28, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.plain).focusEffectDisabled().keyboardShortcut("s", modifiers: [.command, .control])
            .help(hideSidebar ? "Show the left panel (⌃⌘S)" : "Hide the left panel (⌃⌘S)")
            .accessibilityLabel(hideSidebar ? "Show the left panel" : "Hide the left panel")
            .padding(.leading, 80).padding(.top, 4)
        }
        .ignoresSafeArea(edges: .top)
        .foregroundStyle(Color.ink)
        .onAppear { MainWindow.open = { openWindow(id: "main") } }
        .onChange(of: store.groups) { _, groups in
            if case .group(let id) = page, !groups.contains(where: { $0.id == id }) { page = .home }
        }
        .onChange(of: page) { _, now in
            if now != .settings { (settingsTab, toPlants) = (.general, false) }
        }
        .onChange(of: store.showAbout, initial: true) { _, show in
            if show { page = .about; store.showAbout = false }
        }
        .onChange(of: store.resets) { page = .home }
        .onChange(of: store.choosePlant, initial: true) { _, choose in
            guard choose else { return }
            (settingsTab, toPlants, page, store.choosePlant) = (.mascot, true, .settings, false)
            // A new page, so that it starts at the plants even when Settings was open already.
            visit += 1
        }
        .sheet(item: $editing) { e in
            switch e {
            case .task(let t): TaskEditor(task: t)
            case .group(let g): GroupEditor(group: g)
            case .todo(let t): TodoEditor(todo: t)
            case .pause(let day): PauseEditor(day: day)
            }
        }
        .alert("Something went wrong", isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) {
            Button("OK") {}
        } message: { Text(store.problem ?? "") }
    }
}

struct Sidebar: View {
    @EnvironmentObject private var store: Store
    @Binding var page: Page
    @Binding var editing: Editing?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Text(verbatim: "不屈").font(.logo(23)).foregroundStyle(Color.brand)
                    Text(verbatim: "Fukutsu").font(.logo(15))
                }
                .padding(.leading, 10).padding(.bottom, 14)
                .accessibilityElement(children: .ignore).accessibilityLabel("Fukutsu").accessibilityAddTraits(.isHeader)

                item("Home", "calendar", .home).keyboardShortcut("1")
                item("Timetable", "calendar.day.timeline.left", .timetable).keyboardShortcut("7")
                item("One-off tasks", "tray", .todos, badge: store.data.todosDue(store.today).count).keyboardShortcut("2")
                item("Year", "square.grid.3x3", .year).keyboardShortcut("3")
                item("Stats", "chart.bar", .stats).keyboardShortcut("4")
                item("Weekly review", "text.badge.checkmark", .review).keyboardShortcut("5")
                item("Insights", "lightbulb", .insights).keyboardShortcut("6")

                if !store.groups.isEmpty {
                    Text("Groups").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.quiet)
                        .padding(.leading, 10).padding(.top, 22).padding(.bottom, 6)
                }
                ForEach(store.groups) { g in item(g.name, "number", .group(g.id), tint: g.color?.shade) }
            }
            .padding(.horizontal, 10).padding(.top, 48).padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 2) {
                item("Settings", "gearshape", .settings).keyboardShortcut(",")
                item("About", "info.circle", .about)
            }
            .padding(10).background(Color.sidebar)
        }
        .background(Color.sidebar)
        // ⌘N without a visible button; pages have their own.
        .background { Button("Add task", action: addTask).keyboardShortcut("n").opacity(0).accessibilityHidden(true) }
    }

    private func addTask() {
        if page == .todos {
            editing = .todo(Todo(name: "", created: store.today, due: store.today))
            return
        }
        var t = TaskItem(name: "", created: store.today)
        if case .group(let id) = page { t.groupID = id }
        if page == .timetable { t.time = TimeRange(start: 9 * 60, end: 10 * 60) }
        editing = .task(t)
    }

    private func item(_ name: String, _ symbol: String, _ target: Page, tint: Color? = nil, badge: Int = 0) -> some View {
        let on = page == target
        return Button { page = target } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 15)).frame(width: 22)
                    .foregroundStyle(tint ?? (on ? Color.brand : Color.quiet))
                Text(name).font(.system(size: 14)).lineLimit(1).foregroundStyle(on ? Color.brand : Color.ink)
                Spacer(minLength: 0)
                if badge > 0 { Text("\(badge)").font(.system(size: 12)).monospacedDigit().foregroundStyle(Color.quiet) }
            }
            .padding(.horizontal, 10).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 7).fill(on ? Color.selection : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct PageTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.system(size: 26, weight: .bold)).accessibilityAddTraits(.isHeader) }
}
