import SwiftUI

/// A round button beside the cat that makes him do something. It comes when he is pointed at, and goes soon after.
@MainActor
final class PlayButton {
    private static let size: CGFloat = 28
    private let press: () -> Void
    private var panel: NSPanel?
    private var watch: Timer?
    /// How often in a row the pointer was somewhere else.
    private var away = 0
    private var onRight = true
    /// The cat's window, as pointing at him keeps the button there too.
    private var cat = NSRect.zero

    init(press: @escaping () -> Void) { self.press = press }

    var shown: Bool { panel?.isVisible == true }

    func show(beside cat: NSRect, in screen: NSRect) {
        if panel == nil {
            let host = FirstClickHost(rootView: Face(press: press))
            host.frame.size = CGSize(width: Self.size, height: Self.size)
            host.sizingOptions = []
            panel = NSPanel.floating(host)
        }
        // On one side for as long as it shows, so it doesn't jump when he turns.
        onRight = cat.maxX + Self.size + 8 < screen.maxX
        away = 0
        place(beside: cat)
        panel?.orderFrontRegardless()
        watch?.invalidate()
        let t = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.check() } }
        RunLoop.main.add(t, forMode: .common)
        watch = t
    }

    func place(beside cat: NSRect) {
        self.cat = cat
        panel?.setFrameOrigin(NSPoint(x: onRight ? cat.maxX + 2 : cat.minX - Self.size - 2, y: cat.minY + 20))
    }

    func hide() {
        watch?.invalidate()
        watch = nil
        panel?.orderOut(nil)
    }

    private func check() {
        guard let panel else { return }
        away = cat.union(panel.frame).insetBy(dx: -6, dy: -6).contains(NSEvent.mouseLocation) ? 0 : away + 1
        if away > 2 { hide() }
    }

    private struct Face: View {
        let press: () -> Void
        @State private var over = false

        var body: some View {
            Button(action: press) {
                Image(systemName: "pawprint.fill").font(.system(size: 12)).foregroundStyle(over ? Color.page : Color.brand)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(over ? Color.brand : Color.page))
                    .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain).onHover { over = $0 }.padding(1)
            .accessibilityLabel("Play with your companion")
        }
    }
}

/// Its buttons work on the first click, without bringing Fukutsu forward.
final class FirstClickHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
