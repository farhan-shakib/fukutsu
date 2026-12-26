import SwiftUI

/// The plant that is out, on a card that stays in the corner of Home: a ring that fills as it grows, its name and its count.
/// A click on the ring offers to replace or remove it. Without a plant, a plus sign to choose one.
struct PlantRing: View {
    static let height: CGFloat = 124
    @EnvironmentObject private var store: Store
    private let size: CGFloat = 100, line: CGFloat = 5.5
    @State private var open = false

    var body: some View {
        Group { if let plant = store.data.plant { growing(plant) } else { empty } }
            .lineLimit(1).fixedSize()
            .padding(.leading, 12).padding(.trailing, 18).frame(height: Self.height)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.page).shadow(color: .black.opacity(0.12), radius: 10, y: 3))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.hairline, lineWidth: 1).allowsHitTesting(false))
    }

    private func choose() { store.choosePlant = true }

    private var track: some View { Circle().strokeBorder(Color.ink.opacity(0.1), lineWidth: line) }

    private var empty: some View {
        Button(action: choose) {
            HStack(spacing: 13) {
                Image(systemName: "plus").font(.system(size: 28, weight: .medium)).foregroundStyle(Color.brand)
                    .frame(width: size, height: size).background(track)
                Text("Add a plant").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func growing(_ plant: Plant) -> some View {
        let garden = store.data.garden
        // The stage picked under Debug comes first, as for the plant on the screen.
        let stage = store.stage, part = stage?.part ?? garden.part(plant)
        let bloomed = stage == nil ? garden[plant].bloomed : part >= 1 ? garden[plant].bloomed ?? store.today : nil
        let count = stage == nil ? garden.count(plant) : Int(part * Double(plant.days))
        HStack(spacing: 13) {
            Button { open = true } label: {
                TimelineView(.everyMinute) { now in
                    picture(plant, part, night: stage.map { $0 == .night } ?? GardenPlan.isNight(TimeRange.minutes(now.date)))
                }
                .frame(width: size, height: size)
                .background(track)
                .overlay(Circle().inset(by: line / 2).trim(from: 0, to: part)
                    .stroke(TaskColor.green.shade, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90)).opacity(part > 0 ? 1 : 0))
                .animation(.easeOut(duration: 0.4), value: part)
                .contentShape(Circle())
            }
            .buttonStyle(.plain).help("Replace or remove")
            .popover(isPresented: $open, arrowEdge: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    row("Replace", "arrow.triangle.2.circlepath", action: choose)
                    row("Remove", "tray.and.arrow.down") { store.arrange { $0.garden.putAway() } }
                }
                .padding(8).frame(width: 150)
            }
            .accessibilityLabel(plant.name + (bloomed != nil ? ", in full bloom" : ", \(count) of \(plant.days) days"))
            VStack(alignment: .leading, spacing: 3) {
                Text(plant.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.ink).accessibilityHidden(true)
                Text(bloomed.map { "Bloomed \(store.data.settings.dayMonth($0).main)" } ?? "\(count)/\(plant.days)")
                    .font(.system(size: 13)).monospacedDigit().foregroundStyle(Color.quiet).accessibilityHidden(true)
                if store.spentPlant == plant {
                    Button(action: choose) {
                        Text("Choose next").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.page)
                            .padding(.horizontal, 11).frame(height: 22).background(Capsule().fill(Color.brand)).contentShape(Capsule())
                    }
                    .buttonStyle(.plain).padding(.top, 2).accessibilityLabel("Choose the next plant")
                }
            }
        }
    }

    private func row(_ name: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button { open = false; action() } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(Color.quiet)
                Text(name).foregroundStyle(Color.ink)
                Spacer()
            }
            .font(.system(size: 13)).padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func picture(_ plant: Plant, _ part: Double, night: Bool) -> some View {
        if let image = PlantArt.thumbnail(plant, part, tight: true, night: night) {
            // As large as the ring allows, measured by what is drawn and not by the picture's corners.
            let around = Self.circle(around: image), scale = min(2, (size / 2 - line - 1.5) / around.radius)
            let w = CGFloat(image.width), h = CGFloat(image.height)
            Image(decorative: image, scale: 1).interpolation(scale < 1 ? .high : .none).resizable().frame(width: w * scale, height: h * scale)
                .offset(x: (w / 2 - around.center.x) * scale, y: (h / 2 - around.center.y) * scale)
                .frame(width: size - line * 2, height: size - line * 2).clipShape(Circle())
        }
    }

    private static var circles: [ObjectIdentifier: (center: CGPoint, radius: CGFloat)] = [:]

    /// The smallest circle around a plant. The lowest row is left out, as petals lie there on the ground.
    /// `PlantArt` keeps its pictures, so each is measured once.
    private static func circle(around image: CGImage) -> (center: CGPoint, radius: CGFloat) {
        if let known = circles[ObjectIdentifier(image)] { return known }
        let bits = NSBitmapImageRep(cgImage: image)
        var corners: [CGPoint] = []
        for y in 0..<max(1, image.height - 1) {
            let filled = (0..<image.width).filter { (bits.colorAt(x: $0, y: y)?.alphaComponent ?? 0) > 0.5 }
            guard let first = filled.first, let last = filled.last else { continue }
            for x in [first, last + 1] { corners += [CGPoint(x: x, y: y), CGPoint(x: x, y: y + 1)] }
        }
        var c = CGPoint(x: CGFloat(image.width) / 2, y: CGFloat(image.height) / 2)
        func far(_ p: CGPoint) -> CGFloat { hypot(p.x - c.x, p.y - c.y) }
        // Moving towards the farthest corner, less each time, ends in the middle.
        for n in 2..<500 {
            guard let f = corners.max(by: { far($0) < far($1) }) else { break }
            c = CGPoint(x: c.x + (f.x - c.x) / CGFloat(n), y: c.y + (f.y - c.y) / CGFloat(n))
        }
        let found = (center: c, radius: max(1, corners.map(far).max() ?? hypot(c.x, c.y)))
        circles[ObjectIdentifier(image)] = found
        return found
    }
}
