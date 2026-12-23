import SwiftUI

struct AboutView: View {
    /// The logo as drawn. The version macOS gives an app has a glossy rim, which looks blurry this large.
    private static let logo = NSImage(named: "AppIcon") ?? NSApp.applicationIconImage!

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Image(nsImage: Self.logo).resizable().interpolation(.high).frame(width: 144, height: 144).accessibilityHidden(true)
                Text(verbatim: "Fukutsu").font(.logo(24)).padding(.top, 12).accessibilityAddTraits(.isHeader)

                VStack(spacing: 16) {
                    Text("不屈 means “Unbending”.").fontWeight(.semibold)
                    Text("Strength grows from small things, done again today.")
                    Text("A missed day is only a day. A day of rest is part of the road. What matters is coming back.")
                    Text("So keep it small, keep it honest, and begin again tomorrow.")
                }
                .font(.system(size: 15)).lineSpacing(5).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: 400).padding(.top, 30)

                Rectangle().fill(Color.hairline).frame(width: 60, height: 1).padding(.vertical, 28)
                Text("Dreamed up by Farhan and built together with Claude, one small step at a time.")
                    .font(.system(size: 12)).foregroundStyle(Color.quiet).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 40).padding(.top, 56).padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
    }
}

/// "About Fukutsu" in the app menu opens the page above.
struct AboutCommand: Commands {
    @ObservedObject var store: Store
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Fukutsu") { store.showAbout = true; openWindow(id: "main") }
        }
    }
}
