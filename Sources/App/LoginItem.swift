import SwiftUI
import ServiceManagement

enum LoginItem {
    /// For a factory reset. A test run must not touch the real app's setting.
    static func turnOff() {
        guard !Storage.isTestRun, [.enabled, .requiresApproval].contains(SMAppService.mainApp.status) else { return }
        try? SMAppService.mainApp.unregister()
    }
}

/// The switch that opens the app at login. macOS keeps the setting, so it is read from there each time.
struct LoginItemToggle: View {
    @State private var status = SMAppService.mainApp.status
    @State private var problem: String?

    var body: some View {
        Toggle("Open Fukutsu when I log in", isOn: Binding(get: { status == .enabled || status == .requiresApproval }, set: set))
            .toggleStyle(.switch).controlSize(.small)
            .onAppear { status = SMAppService.mainApp.status }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                status = SMAppService.mainApp.status
            }
        if status == .requiresApproval {
            HStack {
                Text("macOS needs your OK in Login Items first.").foregroundStyle(Color.quiet)
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
            }
        }
        if let problem {
            Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(Color.brand).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func set(_ on: Bool) {
        problem = nil
        do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
        catch { problem = "This couldn't be changed: \(error.localizedDescription)" }
        status = SMAppService.mainApp.status
        // Waiting for approval also comes back as an error; the button above covers it.
        if status == .requiresApproval { problem = nil }
    }
}
