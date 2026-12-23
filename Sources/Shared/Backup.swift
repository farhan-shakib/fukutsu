import Foundation

/// One dated copy a day in a folder the user picked; the newest 30 are kept.
enum Backup {
    static let keep = 30

    static func name(_ day: String) -> String { "Fukutsu backup \(day).json" }

    /// Only names this app writes, so nothing else in the folder is touched.
    static func isOurs(_ name: String) -> Bool {
        name.range(of: #"^(Fukutsu|ToDo) backup \d{4}-\d{2}-\d{2}\.json$"#, options: .regularExpression) != nil
    }

    /// By the date in the name, whichever app name comes before it.
    static func older(_ a: String, _ b: String) -> Bool { (String(a.suffix(15)), a) < (String(b.suffix(15)), b) }

    static func write(_ data: AppData, to folder: URL, day: String) throws {
        // Never let an empty start replace a good copy.
        guard !data.tasks.isEmpty || !data.todos.isEmpty else { return }
        let new = try Storage.encode(data)
        let file = folder.appendingPathComponent(name(day))
        if (try? Data(contentsOf: file)) != new { try new.write(to: file, options: .atomic) }
        let ours = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter(isOurs).sorted(by: older)
        for old in ours.dropLast(keep) { try FileManager.default.removeItem(at: folder.appendingPathComponent(old)) }
    }
}
