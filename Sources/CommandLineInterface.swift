import Foundation

let usage = """
usage: wingman-af                      run the menu bar app
  --apps [list | add <bundle id> | remove <bundle id>]
  --sessions                           list named Codex sessions, newest first
  --prompts <session name or id>       print the prompts you typed in one session
  --pin <session name or id>           show this session in the pane
  --follow-title                       show the session named like the window title
  --side auto|left|right
  --render-preview <session name or id> <folder>   draw the pane to PNG files, offscreen
  --self-test
  --help
"""

enum CommandLineInterface {
    private struct UsageError: LocalizedError { var errorDescription: String? { "unrecognised command\n" + usage } }

    /// Runs one command and returns its exit status.
    static func run(_ arguments: [String]) -> Int32 {
        do {
            try perform(arguments)
            return 0
        } catch {
            FileHandle.standardError.write(Data(("wingman-af: " + error.localizedDescription + "\n").utf8))
            return 1
        }
    }

    /// Session files can hold pasted terminal output, so control characters are kept away from the terminal.
    private static func printable(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            $0 == "\n" || $0 == "\t" || $0.properties.generalCategory != .control
        }))
    }

    private static func perform(_ arguments: [String]) throws {
        let store = SettingsStore.standard
        let library = SessionLibrary.standard
        func change(_ edit: (inout Settings) -> Void) throws {
            var settings = try store.load()
            edit(&settings)
            try store.save(settings)
        }
        let value = arguments.count > 1 ? arguments[1] : nil
        switch (arguments.first, value, arguments.count) {
        case ("--help", _, 1):
            print(usage)
        case ("--apps", nil, 1), ("--apps", "list", 2):
            try store.load().allowedApps.forEach { print($0) }
        case ("--apps", "add", 3):
            try change { $0.setAllowed(arguments[2], true) }
        case ("--apps", "remove", 3):
            try change { $0.setAllowed(arguments[2], false) }
        case ("--sessions", _, 1):
            try library.sessions().forEach { print($0.id + "  " + printable($0.name)) }
        case ("--prompts", let name?, 2):
            let session = try library.resolve(name)
            let prompts = try library.prompts(sessionID: session.id)
            print("session \(session.id) prompts \(prompts.count)")
            prompts.forEach { print("- " + printable($0)) }
        case ("--render-preview", let name?, 3):
            let session = try library.resolve(name)
            try Preview.write(session: session, prompts: try library.prompts(sessionID: session.id), to: URL(fileURLWithPath: arguments[2]))
        case ("--pin", let name?, 2):
            let session = try library.resolve(name)
            _ = try library.prompts(sessionID: session.id)
            try change { $0.pinnedSession = session.id }
        case ("--follow-title", _, 1):
            try change { $0.pinnedSession = nil }
        case ("--side", let name?, 2):
            guard let side = DockPreference(rawValue: name) else { throw UsageError() }
            try change { $0.side = side }
        default:
            throw UsageError()
        }
    }
}
