import AppKit
import SwiftUI

/// `--render-preview`: draws the real pane and strip to PNG files, for the README. Puts nothing on screen.
enum Preview {
    static func write(session: Session, prompts: [String], to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let controller = try PaneController(showing: session, prompts: prompts, beside: "Codex")
        let list = NSHostingView(rootView: PaneView(controller: controller))
        for (name, height) in [("pane", CGFloat(600)), ("pane-tall", CGFloat(prompts.count * 90 + 160))] {
            try draw(list, CGSize(width: paneWidth, height: height), to: folder.appendingPathComponent(name + ".png"))
        }
        try draw(NSHostingView(rootView: RailView(controller: controller)), railSize, to: folder.appendingPathComponent("strip.png"))
    }

    private static func draw(_ view: NSView, _ size: CGSize, to file: URL) throws {
        view.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        for _ in 0..<6 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
        bitmap.size = size
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: file, options: .atomic)
        window.contentView = nil
    }
}
