import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @State private var restoring: URL?
    @State private var resetting = false
    @Binding var tab: Tab
    /// Starts at the plants, for whoever comes to choose one.
    let toPlants: Bool

    enum Tab: String, CaseIterable {
        case general = "General", dates = "Dates", mascot = "Mascot", backup = "Backup"

        var symbol: String {
            switch self {
            case .general: "slider.horizontal.3"
            case .dates: "calendar"
            case .mascot: "pawprint"
            case .backup: "externaldrive"
            }
        }
    }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    PageTitle("Settings")
                    HStack(spacing: 10) { ForEach(Tab.allCases, id: \.self, content: button) }
                    switch tab {
                    case .general: general
                    case .dates: dates
                    case .mascot: mascot
                    case .backup: backup
                    }
                }
                .font(.system(size: 13))
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 40).padding(.top, 48).padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onAppear { if toPlants { page.scrollTo("Plants", anchor: UnitPoint(x: 0, y: 0.07)) } }
        }
        .confirmationDialog("Restore “\(restoring?.lastPathComponent ?? "")”?", isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }), presenting: restoring) { url in
            Button("Restore") { store.restore(from: url) }
        } message: { _ in Text("This replaces your current tasks and history. A copy of the current ones is kept in Fukutsu's data folder.") }
    }

    private func button(_ t: Tab) -> some View {
        let on = tab == t
        return Button { tab = t } label: {
            HStack(spacing: 8) {
                Image(systemName: t.symbol).font(.system(size: 14)).foregroundStyle(on ? Color.brand : Color.quiet)
                Text(t.rawValue).font(.system(size: 13, weight: .medium)).foregroundStyle(on ? Color.brand : Color.ink)
            }
            .padding(.horizontal, 14).frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 8).fill(on ? Color.selection : .clear))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? .clear : Color.hairline, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var general: some View {
        part("Startup") { LoginItemToggle() }
        part("Menu bar") {
            Toggle("Show what's left today in the menu bar", isOn: Binding(
                get: { store.data.settings.hideMenuBar != true },
                set: { on in store.arrange { $0.settings.hideMenuBar = on ? nil : true } }))
                .toggleStyle(.switch).controlSize(.small)
        }
    }

    private var dates: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Show", selection: Binding(get: { store.data.settings.dates },
                                              set: { d in store.arrange { $0.settings.dates = d } })) {
                Text("Hijri date only").tag(AppSettings.Dates.hijri)
                Text("Gregorian date only").tag(AppSettings.Dates.gregorian)
                Text("Both dates").tag(AppSettings.Dates.both)
            }
            .pickerStyle(.menu).fixedSize()
            if store.data.settings.dates == .both {
                Picker("Main date", selection: Binding(
                    get: { store.data.settings.hijriFirst == true },
                    set: { on in store.arrange { $0.settings.hijriFirst = on ? true : nil } })) {
                    Text("Hijri").tag(true)
                    Text("Gregorian").tag(false)
                }
                .pickerStyle(.segmented).fixedSize()
            }
            if let h = store.data.settings.hijri(store.today) {
                let offset = store.data.settings.hijriOffset ?? Hijri.usualOffset()
                Stepper(value: Binding(get: { offset }, set: { n in store.arrange { $0.settings.hijriOffset = n } }), in: -3...3) {
                    Text("Hijri date today: \(h.text)").fontWeight(.medium)
                }
                Text("\(offset == 0 ? "Same as" : "\(abs(offset)) \(abs(offset) == 1 ? "day" : "days") \(offset < 0 ? "behind" : "ahead of")") the Saudi calendar. If your local moon sighting differs, use the arrows until today's date is right.")
                    .foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var mascot: some View {
        part("Cat", help: CatHelp()) {
            Toggle("Show the cat", isOn: Binding(
                get: { store.data.settings.showCat == true },
                set: { on in store.arrange { $0.settings.showCat = on ? true : nil } }))
                .toggleStyle(.switch).controlSize(.small)
            if Hinge.exists {
                Toggle("Slide when I tilt the screen", isOn: Binding(
                    get: { store.data.settings.noSlide != true },
                    set: { on in store.arrange { $0.settings.noSlide = on ? nil : true } }))
                    .toggleStyle(.switch).controlSize(.small).disabled(store.data.settings.showCat != true)
                Text("Uses the sensor in the hinge, and a little power. It is read only while the cat can be seen.")
                    .foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
            }
            CatPicker().off(store.data.settings.showCat != true, fade: 1)
        }
        part("Plants", help: PlantHelp()) {
            Toggle("Show plants", isOn: Binding(
                get: { store.data.settings.hidePlants != true },
                set: { [today = store.today] on in store.arrange { $0.showPlants(on, today: today) } }))
                .toggleStyle(.switch).controlSize(.small)
            Toggle("Show on Home", isOn: Binding(
                get: { store.data.settings.hideHomePlant != true },
                set: { on in store.arrange { $0.settings.hideHomePlant = on ? nil : true } }))
                .toggleStyle(.switch).controlSize(.small).disabled(store.data.settings.hidePlants == true)
            PlantPicker().off(store.data.settings.hidePlants == true)
        }
    }

    @ViewBuilder private var backup: some View {
        let folder = store.data.settings.backupFolder
        VStack(alignment: .leading, spacing: 12) {
            Text(folder.map { "A copy is saved every day you use Fukutsu in \(($0 as NSString).abbreviatingWithTildeInPath). The newest 30 are kept." }
                 ?? "Backup is off. Choose a folder to save a copy there every day you use Fukutsu. A folder in iCloud Drive or on another disk also protects you if this Mac is lost.")
                .fixedSize(horizontal: false, vertical: true)
            if let p = store.backupProblem {
                Label(p, systemImage: "exclamationmark.triangle").foregroundStyle(Color.brand).fixedSize(horizontal: false, vertical: true)
            } else if folder != nil, let d = store.lastBackup {
                Text("Last checked \(d.formatted(date: .omitted, time: .shortened))").foregroundStyle(Color.quiet)
            }
            HStack {
                Button(folder == nil ? "Choose Folder…" : "Change Folder…", action: choose)
                if folder != nil {
                    Button("Back Up Now") { store.backUp() }
                    Button("Turn Off") { store.arrange { $0.settings.backupFolder = nil } }
                }
                Spacer()
                Button("Restore…", action: pickBackup)
            }
        }
        part("Factory reset") {
            Text("Erases your tasks, history, plants and settings, and starts Fukutsu as new. Backups you saved are kept.")
                .foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
            Button { resetting = true } label: { Text("Reset Fukutsu…").foregroundStyle(Color.brand) }
                .confirmationDialog("Erase everything in Fukutsu?", isPresented: $resetting) {
                    Button("Erase Everything", role: .destructive) { store.reset() }
                } message: { Text("Your tasks, history, plants and settings are erased. A copy of them is kept in Fukutsu's data folder, and backups you saved are left alone.") }
        }
    }

    private func part(_ title: String, help: (some View)? = EmptyView?.none, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 14, weight: .bold))
                if let help { HelpButton(title: title) { help } }
            }
            .id(title)
            Rectangle().fill(Color.hairline).frame(height: 1)
            content()
        }
    }

    private func choose() {
        let p = NSOpenPanel()
        (p.canChooseDirectories, p.canChooseFiles, p.canCreateDirectories) = (true, false, true)
        p.prompt = "Back Up Here"
        guard p.runModal() == .OK, let url = p.url else { return }
        store.arrange { $0.settings.backupFolder = url.path }
        store.backUp()
    }

    private func pickBackup() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.json]
        if let f = store.data.settings.backupFolder { p.directoryURL = URL(fileURLWithPath: f) }
        guard p.runModal() == .OK else { return }
        restoring = p.url
    }
}

private extension View {
    /// Gray, and without clicks, while what they choose is turned off. Buttons already fade by themselves then, so the cats need no more.
    func off(_ off: Bool, fade: Double = 0.6) -> some View { disabled(off).saturation(off ? 0 : 1).opacity(off ? fade : 1) }
}
