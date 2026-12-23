import Foundation

/// One file that the menu bar item, the pane and the command line share. The running app re-reads it on change.
struct Settings: Codable, Equatable {
    static let codexBundleID = "com.openai.codex"

    var side: DockPreference = .automatic
    /// Bundle ids the pane may sit beside.
    var allowedApps: [String] = [Settings.codexBundleID]
    /// A session id chosen by hand. nil means: follow the window title.
    var pinnedSession: String?

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        side = try values.decodeIfPresent(DockPreference.self, forKey: .side) ?? .automatic
        allowedApps = try values.decodeIfPresent([String].self, forKey: .allowedApps) ?? [Settings.codexBundleID]
        pinnedSession = try values.decodeIfPresent(String.self, forKey: .pinnedSession)
    }

    func allows(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return allowedApps.contains { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    mutating func setAllowed(_ bundleID: String, _ allowed: Bool) {
        allowedApps.removeAll { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
        if allowed { allowedApps.append(bundleID) }
    }
}

struct SettingsStore {
    let file: URL

    static var standard: SettingsStore {
        let folder = ProcessInfo.processInfo.environment["WINGMAN_STATE_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/wingman-af", isDirectory: true)
        return SettingsStore(file: folder.appendingPathComponent("settings.json"))
    }

    /// A missing file is a first run. An unreadable one is an error, never silently the defaults.
    func load() throws -> Settings {
        guard FileManager.default.fileExists(atPath: file.path) else { return Settings() }
        return try JSONDecoder().decode(Settings.self, from: Data(contentsOf: file))
    }

    func save(_ settings: Settings) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(settings).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    var modified: Date? {
        (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
    }
}
