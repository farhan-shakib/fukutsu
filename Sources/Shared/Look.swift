import SwiftUI

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { a in
            let v = a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                           blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }
    /// Cardinal red, lighter in dark mode.
    static let brand = Color(light: 0xc41e3a, dark: 0xf06e86)
    static let good = Color(light: 0x058527, dark: 0x4fb866)
    static let page = Color(light: 0xffffff, dark: 0x1f1f1f)
    static let sidebar = Color(light: 0xfcfaf8, dark: 0x272625)
    static let selection = Color(light: 0xf9e4e8, dark: 0x472a31)
    static let ink = Color(light: 0x202020, dark: 0xececec)
    static let quiet = Color(light: 0x6b6b6b, dark: 0xa3a3a3)
    static let skipped = Color(light: 0x8a8a8a, dark: 0x8f8f8f)
    static let ring = Color(light: 0xb5b5b5, dark: 0x6d6d6d)
    static let hairline = Color(light: 0xececec, dark: 0x363636)
}

extension TaskColor {
    /// Dark enough in light mode to read as text on white, and the reverse.
    var shade: Color {
        switch self {
        case .red: Color(light: 0xcc3d1f, dark: 0xf0745a)
        case .orange: Color(light: 0xc2570c, dark: 0xf08a4b)
        case .gold: Color(light: 0x966900, dark: 0xd9a520)
        case .green: .good
        case .teal: Color(light: 0x00796b, dark: 0x2bb5a3)
        case .blue: Color(light: 0x1f6fd1, dark: 0x5a9ff0)
        case .violet: Color(light: 0x6a4ce2, dark: 0x9887ef)
        case .pink: Color(light: 0xc2387a, dark: 0xe56a9f)
        }
    }
}

/// The mark inside a grid cell, shared by the app and the widget.
struct CellMark: View {
    let state: CellState
    var size: CGFloat = 20
    var strong = false
    var color = Color.good
    var unit: String?
    /// A day that asks for nothing.
    var rest = false

    /// A snowflake in a broken ring. The ring's outer edge is exactly `size`, like every
    /// other circle; the snowflake takes the rest, just clear of the lines.
    private var skipMark: some View {
        let line = size * 0.06, step = .pi * (size - line) / 12
        return ZStack {
            Circle().inset(by: line / 2)
                .stroke(style: StrokeStyle(lineWidth: line, dash: [step * 0.6, step * 0.4], dashPhase: step * 0.3))
            // The icon fills 20 of its 24 units.
            Image(nsImage: MuiIcon.acUnitRounded).resizable().renderingMode(.template)
        }
        .foregroundStyle(Color.skipped).frame(width: size, height: size)
    }

    var body: some View {
        switch state {
        case .blank where rest && !strong:
            Circle().fill(Color.ring.opacity(0.7)).frame(width: 4, height: 4).frame(width: size, height: size)
        case .blank:
            Circle().strokeBorder(strong ? color : Color.ring.opacity(0.6), lineWidth: strong ? 1.5 : 1)
                .frame(width: size, height: size)
        case .done:
            Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(color)
                .frame(width: size, height: size)
                .background(Circle().fill(color.opacity(0.13)))
                .overlay(Circle().strokeBorder(color, lineWidth: 1.5))
        case .skipped:
            skipMark
        case .count(let n, let reached):
            VStack(spacing: 0) {
                Text(Number.text(n)).font(.system(size: size * 0.7, weight: reached ? .semibold : .regular)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
                    .foregroundStyle(reached ? color : Color.ink)
                if let unit {
                    Text(unit).font(.system(size: size * 0.48)).foregroundStyle(Color.quiet)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
    }
}

extension CellState {
    var spoken: String {
        switch self {
        case .blank: "not marked"
        case .done: "done"
        case .skipped: "skipped"
        case .count(let n, let reached): reached ? "\(Number.text(n)), target reached" : Number.text(n)
        }
    }
}
