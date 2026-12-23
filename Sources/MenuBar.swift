import AppKit
import ApplicationServices

final class MenuBar: NSObject, NSMenuDelegate {
    private let controller: PaneController
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(controller: PaneController) {
        self.controller = controller
        super.init()
        item.button?.image = NSImage(systemSymbolName: "rectangle.righthalf.inset.filled", accessibilityDescription: "wingman-af")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = controller.settings
        menu.addItem(withTitle: "Show the pane beside", action: nil, keyEquivalent: "")
        for id in settings.allowedApps {
            menu.addItem(BlockItem(Self.name(id), on: true) { [controller] in controller.change { $0.setAllowed(id, false) } })
        }
        if let front = NSWorkspace.shared.frontmostApplication, let id = front.bundleIdentifier, !settings.allows(id), front != .current {
            menu.addItem(BlockItem("Add " + (front.localizedName ?? id), on: false) { [controller] in controller.change { $0.setAllowed(id, true) } })
        }
        menu.addItem(.separator())
        for side in DockPreference.allCases {
            menu.addItem(BlockItem("Side: " + side.rawValue, on: settings.side == side) { [controller] in controller.change { $0.side = side } })
        }
        menu.addItem(.separator())
        if !AXIsProcessTrusted() {
            menu.addItem(BlockItem("Allow Accessibility...", on: false) {
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            })
        }
        menu.addItem(BlockItem("Quit wingman-af", on: false) { NSApp.terminate(nil) })
    }

    private static func name(_ id: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?.deletingPathExtension().lastPathComponent ?? id
    }
}

private final class BlockItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, on: Bool, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        state = on ? .on : .off
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { run() }
}
