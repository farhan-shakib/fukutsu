import SwiftUI

/// The plant that is out, for the space beside the days on Home: a ring that fills as it grows, its name and its count.
struct PlantRing: View {
    @EnvironmentObject private var store: Store
    private let size: CGFloat = 52, line: CGFloat = 3.5

    var body: some View {
        let garden = store.data.garden
        if let plant = garden.plant {
            let part = garden.part(plant), bloomed = garden[plant].bloomed
            HStack(spacing: 11) {
                picture(plant, part).frame(width: size, height: size)
                    .background(Circle().strokeBorder(Color.ink.opacity(0.1), lineWidth: line))
                    .overlay(Circle().inset(by: line / 2).trim(from: 0, to: part)
                        .stroke(TaskColor.green.shade, style: StrokeStyle(lineWidth: line, lineCap: .round))
                        .rotationEffect(.degrees(-90)).opacity(part > 0 ? 1 : 0))
                    .animation(.easeOut(duration: 0.4), value: part)
                VStack(alignment: .leading, spacing: 2) {
                    Text(plant.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.ink)
                    Text(bloomed.map { "Bloomed \(store.data.settings.dayMonth($0).main)" } ?? "\(garden.count(plant))/\(plant.days)")
                        .font(.system(size: 12)).monospacedDigit().foregroundStyle(Color.quiet)
                }
                .lineLimit(1)
            }
            // Never taller than the days beside it, so the page stays where it is with or without a plant.
            .frame(height: 40)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(plant.name + (bloomed != nil ? ", in full bloom" : ", \(garden.count(plant)) of \(plant.days) days"))
        }
    }

    @ViewBuilder private func picture(_ plant: Plant, _ part: Double) -> some View {
        if let image = PlantArt.thumbnail(plant, part, tight: true) {
            // As large as the ring allows, corners included.
            let w = CGFloat(image.width), h = CGFloat(image.height), scale = min(1.5, (size - line * 2 - 3) / hypot(w, h))
            Image(decorative: image, scale: 1).interpolation(scale < 1 ? .high : .none).resizable().frame(width: w * scale, height: h * scale)
        }
    }
}
