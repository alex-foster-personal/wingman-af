import AppKit
import SwiftUI

/// Follows the window of the app in front and keeps the prompt pane beside it.
final class PaneController: ObservableObject {
    @Published private(set) var settings: Settings
    @Published private(set) var appName = ""
    @Published private(set) var session: Session?
    @Published private(set) var sessions: [Session] = []
    @Published private(set) var prompts: [String] = []
    @Published private(set) var message = "Waiting for an allowed app"
    /// Kept apart from `message`, which the next refresh replaces.
    @Published private(set) var saveError: String?
    @Published private(set) var collapsed = false

    private let store = SettingsStore.standard
    private let library = SessionLibrary.standard
    private var modified: Date?
    private var pane: NSPanel?
    private var rail: NSPanel?
    private var timer: Timer?
    private var hostPID: pid_t?
    private var windowTitle = ""
    private var loadedKey: String?
    private var generation = 0
    private var lastTarget: CGRect?
    private var stillTicks = 0
    private var tick = 0

    init() throws {
        settings = try SettingsStore.standard.load()
        modified = SettingsStore.standard.modified
    }

    /// A fixed session for `--render-preview`. Never started, so it follows no window.
    init(showing session: Session, prompts: [String], beside appName: String) throws {
        settings = try SettingsStore.standard.load()
        settings.pinnedSession = session.id
        self.appName = appName
        self.session = session
        self.prompts = prompts
    }

    func start() {
        pane = makePanel(PaneView(controller: self))
        rail = makePanel(RailView(controller: self))
        let timer = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in self?.onTick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func change(_ edit: (inout Settings) -> Void) {
        edit(&settings)
        do {
            try store.save(settings)
            modified = store.modified
            saveError = nil
        } catch { saveError = "Settings not saved: " + error.localizedDescription }
        loadedKey = nil
        refresh()
    }

    func toggleCollapsed() {
        collapsed.toggle()
        refresh()
    }

    func reload() {
        loadedKey = nil
        refresh()
    }

    /// Every 120 ms while the window moves, every 480 ms once it has been still for about two seconds.
    private func onTick() {
        tick += 1
        if stillTicks > 16 && tick % 4 != 0 { return }
        if let changed = store.modified, changed != modified {
            modified = changed
            do {
                settings = try store.load()
                loadedKey = nil
            } catch { message = "Settings unreadable: " + error.localizedDescription }
        }
        refresh()
    }

    private func refresh() {
        guard let pane, let rail else { return }
        guard let host = findHostWindow() else {
            stillTicks += 1
            pane.orderOut(nil)
            rail.orderOut(nil)
            return
        }
        hostPID = host.pid
        if appName != host.appName { appName = host.appName }
        if host.target == lastTarget { stillTicks += 1 } else { stillTicks = 0; lastTarget = host.target }
        windowTitle = host.title
        loadIfNeeded()

        let full = collapsed ? nil : paneFrame(target: host.target, visibleFrame: host.visibleFrame, preference: settings.side)
        if let full {
            rail.orderOut(nil)
            show(pane, at: full)
        } else if let strip = railFrame(target: host.target, visibleFrame: host.visibleFrame, preference: settings.side) {
            pane.orderOut(nil)
            show(rail, at: strip)
        } else {
            pane.orderOut(nil)
            rail.orderOut(nil)
        }
    }

    private func show(_ panel: NSPanel, at frame: CGRect) {
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    /// Reads the session list and one transcript, off the main thread, when the choice or the title changes.
    private func loadIfNeeded() {
        let pinned = settings.pinnedSession
        let title = windowTitle
        let key = pinned.map { "pin:" + $0 } ?? "title:" + title
        guard key != loadedKey else { return }
        loadedKey = key
        generation += 1
        let current = generation
        session = nil
        prompts = []
        message = "Reading..."
        let library = library
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let named = (try? library.sessions()) ?? []
            let result = Result { () -> (Session, [String]) in
                if pinned == nil && title.isEmpty { throw TitleUnreadable() }
                let session = try library.resolve(pinned ?? title)
                return (session, try library.prompts(sessionID: session.id))
            }
            DispatchQueue.main.async {
                guard let self, self.generation == current else { return }
                self.sessions = named
                switch result {
                case .success(let (session, prompts)):
                    self.session = session
                    self.prompts = prompts
                    self.message = prompts.isEmpty ? "No prompts marked user.text in this session" : ""
                case .failure(let error):
                    self.message = error.localizedDescription
                }
            }
        }
    }

    private struct TitleUnreadable: LocalizedError {
        var errorDescription: String? { "This window's title cannot be read. Choose a session above, or allow Accessibility from the menu bar item." }
    }

    private struct HostWindow {
        let pid: pid_t
        let appName: String
        let title: String
        let target: CGRect
        let visibleFrame: CGRect
    }

    private func findHostWindow() -> HostWindow? {
        var application = NSWorkspace.shared.frontmostApplication
        // Using this app's own menu must not lose the window the pane was following.
        if application?.processIdentifier == ProcessInfo.processInfo.processIdentifier, let hostPID {
            application = NSRunningApplication(processIdentifier: hostPID)
        }
        guard let application, settings.allows(application.bundleIdentifier),
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        let pid = application.processIdentifier
        let focused = Windows.focused(for: pid)
        guard let window = Windows.select(Windows.candidates(for: pid, from: list), focused: focused) else { return nil }

        let middle = CGPoint(x: window.bounds.midX, y: window.bounds.midY)
        for screen in NSScreen.screens {
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { continue }
            let display = CGDisplayBounds(number.uint32Value)
            guard display.contains(middle) else { continue }
            return HostWindow(
                pid: pid,
                appName: application.localizedName ?? application.bundleIdentifier ?? "App",
                title: focused?.title ?? window.title,
                target: appKitFrame(for: window.bounds, displayBounds: display, screenFrame: screen.frame),
                visibleFrame: screen.visibleFrame
            )
        }
        return nil
    }

    private func makePanel<Content: View>(_ view: Content) -> NSPanel {
        let content = FirstClickHostingView(rootView: view)
        content.sizingOptions = []
        let panel = PassivePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = content
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        return panel
    }
}

/// Never takes the keyboard from the app beside it.
private final class PassivePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// A panel that is not key must still answer its first click.
private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
