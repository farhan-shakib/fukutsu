import SwiftUI

/// Seven cats and two cubs, each living in its own square. A click sends that one out.
struct CatPicker: View {
    @EnvironmentObject private var store: Store

    private static let names = ["Ginger cat", "Black cat", "Siamese cat", "Hairless cat", "Fluffy white cat", "Gray tabby cat", "Calico cat", "Bengal tiger cub", "Lion cub"]

    var body: some View {
        let out = store.data.settings.cat ?? 1
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100, maximum: 100), spacing: 10)], alignment: .leading, spacing: 10) {
            ForEach(1...Self.names.count, id: \.self) { cat in
                Button { store.arrange { $0.settings.cat = cat } } label: {
                    CatSquare(cat: cat)
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(cat == out ? Color.brand : Color.hairline, lineWidth: cat == out ? 2 : 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.names[cat - 1]).accessibilityAddTraits(cat == out ? .isSelected : [])
            }
        }
    }
}

/// One cat going about its day: strolling from side to side, washing, stretching and lying down.
private struct CatSquare: View {
    let cat: Int
    @Environment(\.accessibilityReduceMotion) private var still

    private struct Part {
        var clip: CatClip, seconds: Double, speed: Double
        /// Where it walks to, from the middle of the square.
        var to: CGFloat?
    }
    private static let day: [Part] = [
        Part(clip: .idle, seconds: 1.25, speed: 8), Part(clip: .walk, seconds: 0.8, speed: 9, to: 20),
        Part(clip: .sit, seconds: 1.5, speed: 1), Part(clip: .lickPaw, seconds: 2.5, speed: 6),
        Part(clip: .walk, seconds: 1.6, speed: 9, to: -20), Part(clip: .stretch, seconds: 1.6, speed: 8),
        Part(clip: .meow, seconds: 1.4, speed: 6), Part(clip: .walk, seconds: 0.8, speed: 9, to: 0),
        Part(clip: .lieDown, seconds: 1, speed: 8), Part(clip: .rest, seconds: 2.5, speed: 1),
    ]
    private static let length = day.map(\.seconds).reduce(0, +)

    var body: some View {
        ZStack(alignment: .bottom) {
            // Between light and dark, so the black cat shows in dark mode too.
            RoundedRectangle(cornerRadius: 10).fill(Color(light: 0xf5f3f1, dark: 0x4a4847))
            // Drawn in one go: moving views around costs far more.
            TimelineView(.animation(minimumInterval: 1 / 12, paused: still)) { context in
                Canvas { canvas, size in
                    // Each starts at another moment, so they don't move as one.
                    let now = still ? 3 : (context.date.timeIntervalSinceReferenceDate + Double(cat) * 5.3).truncatingRemainder(dividingBy: Self.length)
                    let shown = Self.moment(now, cat)
                    guard let image = shown.image else { return }
                    let w = CatClip.size.width * 2, h = CatClip.size.height * 2
                    canvas.translateBy(x: size.width / 2 + shown.x.rounded(), y: size.height - h)
                    if shown.left { canvas.scaleBy(x: -1, y: 1) }
                    canvas.draw(Image(decorative: image, scale: 1).interpolation(.none), in: CGRect(x: -w / 2, y: 0, width: w, height: h))
                }
            }
            .frame(height: 40).padding(.bottom, 26)
        }
        .frame(width: 100, height: 100)
    }

    @MainActor private static func moment(_ now: Double, _ cat: Int) -> (image: CGImage?, x: CGFloat, left: Bool) {
        var start = 0.0, x: CGFloat = 0, left = false
        for part in day {
            let age = now - start
            if let to = part.to { left = to < x }
            if age < part.seconds {
                let frames = part.clip.frames(cat)
                let at = part.to.map { x + ($0 - x) * age / part.seconds } ?? x
                return (frames.isEmpty ? nil : frames[Int(age * part.speed) % frames.count], at, left)
            }
            x = part.to ?? x
            start += part.seconds
        }
        return (CatClip.sit.frames(cat).first, x, left)
    }
}
