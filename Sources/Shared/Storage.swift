import Foundation

enum Storage {
    /// The real home folder, also from inside the widget's sandbox.
    static var realHome: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir))
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    /// TODO_DATA_DIR lets a test run use its own data.
    static var folder: URL {
        if let p = ProcessInfo.processInfo.environment["TODO_DATA_DIR"], !p.isEmpty {
            return URL(fileURLWithPath: p)
        }
        // The app was first called ToDo. The folder and the bundle id keep that name so nothing is lost.
        return realHome.appendingPathComponent("Library/Application Support/ToDoGrid")
    }

    /// A test run must not touch the real app's scheduled notifications.
    static var isTestRun: Bool { ProcessInfo.processInfo.environment["TODO_DATA_DIR"]?.isEmpty == false }

    static var file: URL { folder.appendingPathComponent("data.json") }

    /// nil when there is no file yet; throws when a file exists but can't be read.
    static func load() throws -> AppData? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try JSONDecoder().decode(AppData.self, from: Data(contentsOf: file))
    }

    static func save(_ data: AppData) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try encode(data).write(to: file, options: .atomic)
    }

    static func encode(_ data: AppData) throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(data)
    }

    /// Keeps a copy of the current file before a "restore" or "reset" replaces it.
    static func keepCopy(before what: String) throws {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let stamp = Int(Date().timeIntervalSince1970)
        try FileManager.default.copyItem(at: file, to: folder.appendingPathComponent("data-before-\(what)-\(stamp).json"))
    }

    /// Moves an unreadable file aside so that it is never overwritten.
    static func setAsideUnreadable() throws -> URL {
        let stamp = Int(Date().timeIntervalSince1970)
        let dest = folder.appendingPathComponent("data-unreadable-\(stamp).json")
        try FileManager.default.moveItem(at: file, to: dest)
        return dest
    }
}
