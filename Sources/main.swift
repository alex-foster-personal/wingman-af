import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller: PaneController
    private var menuBar: MenuBar?

    init(controller: PaneController) { self.controller = controller }

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
        menuBar = MenuBar(controller: controller)
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "--self-test" { exit(runSelfTest() ? 0 : 1) }
// Any argument is a command, so a mistyped one is reported and never starts the app.
if !arguments.isEmpty { exit(CommandLineInterface.run(arguments)) }

let controller: PaneController
do { controller = try PaneController() } catch {
    FileHandle.standardError.write(Data("wingman-af: cannot read \(SettingsStore.standard.file.path): \(error.localizedDescription)\n".utf8))
    exit(2)
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate(controller: controller)
app.delegate = delegate
app.run()
