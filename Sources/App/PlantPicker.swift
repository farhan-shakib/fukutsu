import SwiftUI

/// All the plants, each with how far it has come. One of them can be out at a time.
struct PlantPicker: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("Garden", Plant.garden)
            row("Exotic", Plant.exotic)
        }
    }

    private func row(_ title: String, _ plants: [Plant]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.quiet)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 128, maximum: 128), spacing: 10)], alignment: .leading, spacing: 10) {
                ForEach(plants, id: \.self) { PlantCard(plant: $0) }
            }
        }
    }
}

private struct PlantCard: View {
    @EnvironmentObject private var store: Store
    let plant: Plant

    var body: some View {
        let grown = store.data.garden[plant], out = store.data.garden.plant == plant
        VStack(spacing: 3) {
            picture(faint: grown.total == 0 && !out).frame(height: 90, alignment: .bottom).padding(.bottom, 6).accessibilityHidden(true)
            Text(plant.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
            Text(progress(grown)).font(.system(size: 11)).foregroundStyle(Color.quiet).lineLimit(1)
            Button {
                store.arrange { [today = store.today] in out ? $0.garden.putAway() : $0.garden.deploy(plant, today: today) }
            } label: {
                Text(out ? "Return" : "Deploy").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(out ? Color.ink : Color.brand)
                    .frame(maxWidth: .infinity).frame(height: 24)
                    .background(Capsule().fill(out ? Color.ink.opacity(0.08) : Color.brand.opacity(0.12))).contentShape(Capsule())
            }
            .buttonStyle(.plain).padding(.top, 5)
            .accessibilityLabel("\(out ? "Return" : "Deploy") \(plant.name)")
        }
        .padding(.horizontal, 8).padding(.vertical, 10)
        .frame(width: 128)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(light: 0xf5f3f1, dark: 0x4a4847)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(out ? Color.brand : Color.hairline, lineWidth: out ? 2 : 1))
    }

    /// As it is now. One that hasn't been started shows what it will become, faintly.
    @ViewBuilder private func picture(faint: Bool) -> some View {
        if let image = PlantArt.thumbnail(plant, faint ? 1 : store.data.garden.part(plant)) {
            // Half steps are still whole pixels on a Retina screen.
            let scale = [2, 1.5].first { CGFloat(image.width) * $0 <= 112 && CGFloat(image.height) * $0 <= 90 } ?? 1
            Image(decorative: image, scale: 1).interpolation(.none).resizable()
                .frame(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
                .opacity(faint ? 0.35 : 1)
        }
    }

    private func progress(_ grown: Grown) -> String {
        if let day = grown.bloomed { return "Bloomed \(store.data.settings.dayMonth(day).main)" }
        return "\(store.data.garden.count(plant)) of \(plant.days) \(plant.days == 1 ? "day" : "days")"
    }
}

/// For trying out the plants before the real days have passed.
struct PlantDebug: View {
    @EnvironmentObject private var store: Store
    @State private var doing: String?

    var body: some View {
        Picker("Stage", selection: $store.stage) {
            Text("Real").tag(PlantStage?.none)
            ForEach(PlantStage.allCases, id: \.self) { Text($0.rawValue).tag(PlantStage?.some($0)) }
        }
        .pickerStyle(.segmented).fixedSize().disabled(store.data.garden.plant == nil)
        HStack(spacing: 10) {
            Button("Make the Cat Interact") { doing = store.playCat() }.disabled(store.data.settings.showCat != true)
            if let doing { Text(doing).foregroundStyle(Color.quiet) }
        }
        Text("Only changes what you see. The days you earned stay as they are, and the real plant is back when Fukutsu opens again.")
            .foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
    }
}
