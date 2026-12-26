import SwiftUI

/// The plant that is out, on a card that stays in the corner of Home: a ring that fills as it grows, its name and its count.
/// Without one, a plus sign to choose one.
struct PlantRing: View {
    static let height: CGFloat = 96
    @EnvironmentObject private var store: Store
    private let size: CGFloat = 72, line: CGFloat = 4.5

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
                Image(systemName: "plus").font(.system(size: 22, weight: .medium)).foregroundStyle(Color.brand)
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
            TimelineView(.everyMinute) { now in
                picture(plant, part, night: stage.map { $0 == .night } ?? GardenPlan.isNight(TimeRange.minutes(now.date)))
            }
            .frame(width: size, height: size)
            .background(track)
            .overlay(Circle().inset(by: line / 2).trim(from: 0, to: part)
                .stroke(TaskColor.green.shade, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90)).opacity(part > 0 ? 1 : 0))
            .animation(.easeOut(duration: 0.4), value: part)
            .accessibilityElement(children: .ignore)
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
                } else {
                    Button(action: choose) {
                        Text("Replace").font(.system(size: 12)).foregroundStyle(Color.brand).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Replace \(plant.name)")
                }
            }
        }
    }

    @ViewBuilder private func picture(_ plant: Plant, _ part: Double, night: Bool) -> some View {
        if let image = PlantArt.thumbnail(plant, part, tight: true, night: night) {
            // As large as the ring allows, corners included.
            let w = CGFloat(image.width), h = CGFloat(image.height), scale = min(2, (size - line * 2 - 3) / hypot(w, h))
            Image(decorative: image, scale: 1).interpolation(scale < 1 ? .high : .none).resizable().frame(width: w * scale, height: h * scale)
        }
    }
}
