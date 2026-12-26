import Foundation

/// The plants that can stand at the bottom of the screen, small to big. Their names are stored in the data file.
enum Plant: String, CaseIterable {
    case mushroom, rainLily, catGrass, crocus, hyacinth, paperwhite, ixora, marigold, sunflower, hibiscus, chrysanthemum, wisteria
    case bougainvillea, prideOfIndia, cherry, goldenShower, kadam, krishnochura
    case glowshroom, spiderLily, flytrap, waterLily, queen

    /// The ones with a trick once they are fully grown.
    static let exotic: [Plant] = [.glowshroom, .spiderLily, .flytrap, .waterLily, .queen]
    static let garden = allCases.filter { !exotic.contains($0) }

    var name: String {
        switch self {
        case .mushroom: "Mushroom"
        case .rainLily: "Rain lily"
        case .catGrass: "Cat grass"
        case .crocus: "Crocus"
        case .hyacinth: "Hyacinth"
        case .paperwhite: "Paperwhite"
        case .marigold: "Marigold"
        case .sunflower: "Sunflower"
        case .chrysanthemum: "Chrysanthemum"
        case .wisteria: "Wisteria"
        case .cherry: "Cherry tree"
        case .krishnochura: "Royal poinciana"
        case .ixora: "Ixora"
        case .hibiscus: "Hibiscus"
        case .bougainvillea: "Bougainvillea"
        case .prideOfIndia: "Pride of India"
        case .goldenShower: "Golden shower tree"
        case .kadam: "Kadam tree"
        case .glowshroom: "Glowing mushroom"
        case .spiderLily: "Red spider lily"
        case .flytrap: "Venus flytrap"
        case .waterLily: "Water lily"
        case .queen: "Queen of the night"
        }
    }

    /// Days until it is in full bloom.
    var days: Int {
        switch self {
        case .mushroom: 1
        case .rainLily: 3
        case .catGrass: 7
        case .crocus: 15
        case .hyacinth: 20
        case .paperwhite: 30
        case .marigold: 50
        case .sunflower: 65
        case .chrysanthemum: 90
        case .wisteria: 105
        case .cherry: 120
        case .krishnochura: 150
        case .ixora: 45
        case .hibiscus: 75
        case .bougainvillea: 110
        case .prideOfIndia: 115
        case .goldenShower: 130
        case .kadam: 140
        case .glowshroom: 2
        case .spiderLily: 10
        case .flytrap: 40
        case .waterLily: 80
        case .queen: 135
        }
    }
}

/// How far one plant has come. It only ever grows, and rests while it is put away.
struct Grown: Codable, Equatable {
    /// What each day gave it: 1 when something was finished, 2 when everything was.
    var days: [String: Double] = [:]
    /// Days from before plants were kept one by one.
    var before: Int?
    /// The day it came into full bloom.
    var bloomed: String?
    /// That moment has been celebrated.
    var cheered: Bool?
    /// It may stay out in full bloom, without being asked for the next one.
    var kept: Bool?

    var total: Double { Double(before ?? 0) + days.values.reduce(0, +) }
}

/// The plant that is out, and how far each has come.
struct Garden: Codable, Equatable {
    var out: String?
    /// The day it was last put out. Days before that aren't its own.
    var since: String?
    var plants: [String: Grown] = [:]

    var plant: Plant? { out.flatMap(Plant.init) }
    subscript(_ p: Plant) -> Grown { plants[p.rawValue] ?? Grown() }

    /// From 0, a seed, to 1, in full bloom.
    func part(_ p: Plant) -> Double { self[p].bloomed != nil ? 1 : min(0.99, self[p].total / Double(p.days)) }

    /// Whole days so far, never more than it needs.
    func count(_ p: Plant) -> Int { self[p].bloomed != nil ? p.days : min(p.days, Int(self[p].total + 0.001)) }

    mutating func deploy(_ p: Plant, today: String) {
        guard out != p.rawValue else { return }
        (out, since) = (p.rawValue, today)
    }

    mutating func putAway() { (out, since) = (nil, nil) }

    /// Keeps the further grown of each plant, so that restoring a backup never shrinks one.
    mutating func keep(_ other: Garden) {
        (out, since) = (other.out, other.since)
        for (id, theirs) in other.plants where (plants[id]?.bloomed == nil && theirs.bloomed != nil) || theirs.total >= plants[id]?.total ?? 0 {
            if plants[id]?.bloomed == nil || theirs.bloomed != nil { plants[id] = theirs }
        }
    }
}

enum GardenPlan {
    /// How many days back a late tick still counts.
    static let late = 30

    /// What a day is worth. Today grows with every task; a past day counts as one, or two when all was finished.
    static func worth(_ d: AppData, on day: String, today: String) -> Double {
        let p = Stats(today: today, paused: d.paused).progress(d.tasks, on: day)
        let ticked = d.todos.filter { $0.done == day }.count
        let done = p.done + ticked
        guard done > 0 else { return 0 }
        guard d.paused[day] == nil else { return 1 }
        let open = d.todos.filter { t in t.created <= day && t.due.map { $0 <= day } == true && t.done.map { $0 > day } != false }.count
        if p.done >= p.due, open == 0 { return 2 }
        let part = Double(done) / Double(max(p.due, p.done) + ticked + open)
        return day == today ? max(0.05, (part * 100).rounded() / 100) : 1
    }

    /// Gives the plant that is out what its days are worth. Nothing is taken away,
    /// except when everything done today is undone.
    static func grow(_ d: inout AppData, today: String) {
        guard let plant = d.plant, let since = d.garden.since, since <= today else { return }
        var g = d.garden[plant]
        if let b = g.bloomed, b != today { return }
        for s in max(Day.serial(since), Day.serial(today) - late)...Day.serial(today) {
            let day = Day.key(serial: s), worth = worth(d, on: day, today: today)
            // Plants that were out on the same day share it.
            let others = d.garden.plants.filter { $0.key != plant.rawValue }.compactMap { $0.value.days[day] }.reduce(0, +)
            if day == today, worth == 0 { g.days[day] = nil; continue }
            let new = ((worth - others) * 100).rounded() / 100
            if new > g.days[day] ?? 0 { g.days[day] = new }
        }
        g.bloomed = g.total + 0.001 >= Double(plant.days) ? g.bloomed ?? today : nil
        if g.bloomed == nil { (g.cheered, g.kept) = (nil, nil) }
        if g != d.garden[plant] { d.garden.plants[plant.rawValue] = g }
    }

    /// Days before `today` on which something was finished: how the cherry tree grew before there were other plants.
    static func pastDays(_ d: AppData, today: String) -> Int {
        var found = Set(d.todos.compactMap(\.done))
        for t in d.tasks { for day in t.entries.keys where t.isDone(day) { found.insert(day) } }
        return found.filter { $0 < today }.count
    }

    /// Flowers that open or close with the light go by the clock.
    static func isNight(_ minute: Int) -> Bool { minute >= 18 * 60 || minute < 6 * 60 }
}
