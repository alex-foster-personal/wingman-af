import Foundation

struct Session: Equatable {
    let id: String
    let name: String
}

enum SessionError: LocalizedError {
    case noIndex(String)
    case noSuchName(String)
    case sharedName(String)
    case noTranscript(String)

    var errorDescription: String? {
        switch self {
        case .noIndex(let path): "Cannot read \(path). Set CODEX_HOME if Codex keeps its data elsewhere."
        case .noSuchName(let name): "No Codex session is named \"\(name)\""
        case .sharedName(let name): "More than one Codex session is named \"\(name)\". Use its id."
        case .noTranscript(let id): "No transcript file for session \(id)"
        }
    }
}

/// Reads the files Codex keeps on this Mac. Nothing is written and nothing leaves the machine.
struct SessionLibrary {
    let root: URL

    static var standard: SessionLibrary {
        let path = ProcessInfo.processInfo.environment["CODEX_HOME"]
        return SessionLibrary(root: path.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true))
    }

    /// Named sessions, most recently named first. The index is append-only, so a later line renames a session.
    func sessions() throws -> [Session] {
        struct Line: Decodable { let id: String; let thread_name: String }
        let index = root.appendingPathComponent("session_index.jsonl")
        guard let data = try? Data(contentsOf: index) else { throw SessionError.noIndex(index.path) }
        var seen = Set<String>()
        return data.split(separator: UInt8(ascii: "\n")).reversed().compactMap { raw in
            guard let line = try? JSONDecoder().decode(Line.self, from: Data(raw)),
                  UUID(uuidString: line.id) != nil, seen.insert(line.id).inserted else { return nil }
            return Session(id: line.id, name: line.thread_name)
        }
    }

    /// A session id, or a name that exactly one session has. An ambiguous name is an error, never a guess.
    func resolve(_ nameOrID: String) throws -> Session {
        if UUID(uuidString: nameOrID) != nil {
            let known = (try? sessions())?.first { $0.id.caseInsensitiveCompare(nameOrID) == .orderedSame }
            return known ?? Session(id: nameOrID, name: nameOrID)
        }
        let matches = try sessions().filter { $0.name == nameOrID }
        guard let match = matches.first else { throw SessionError.noSuchName(nameOrID) }
        guard matches.count == 1 else { throw SessionError.sharedName(nameOrID) }
        return match
    }

    /// The prompts you typed in one session, oldest first.
    func prompts(sessionID: String) throws -> [String] {
        let folder = root.appendingPathComponent("sessions", isDirectory: true)
        let files = (FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
            .filter { $0.pathExtension == "jsonl" && $0.lastPathComponent.lowercased().contains(sessionID.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        guard !files.isEmpty else { throw SessionError.noTranscript(sessionID) }
        return try files.flatMap { Self.prompts(in: try Data(contentsOf: $0)) }
    }

    /// Only user messages marked `user.text` count: context that Codex adds under the user role has no mark.
    static func prompts(in transcript: Data) -> [String] {
        struct Record: Decodable {
            struct Payload: Decodable {
                struct Metadata: Decodable { let content_item_kinds: [String]? }
                struct Content: Decodable { let type: String; let text: String? }
                let type: String?
                let role: String?
                let content: [Content]?
                let internal_chat_message_metadata_passthrough: Metadata?
            }
            let type: String
            let payload: Payload?
        }
        return transcript.split(separator: UInt8(ascii: "\n")).compactMap { raw in
            guard let record = try? JSONDecoder().decode(Record.self, from: Data(raw)),
                  record.type == "response_item", let payload = record.payload,
                  payload.type == "message", payload.role == "user",
                  payload.internal_chat_message_metadata_passthrough?.content_item_kinds?.contains("user.text") == true
            else { return nil }
            let text = (payload.content ?? []).filter { $0.type == "input_text" }.compactMap(\.text).joined(separator: "\n")
            return text.isEmpty ? nil : text
        }
    }
}
