import ApplicationServices
import CoreGraphics
import Foundation

/// A normal top-level window from the Core Graphics window list.
struct WindowCandidate {
    let windowID: CGWindowID
    let bounds: CGRect
    let title: String
}

/// What Accessibility reports about the window that has keyboard focus.
struct FocusedWindow {
    let windowID: CGWindowID?
    let bounds: CGRect?
    let title: String?
}

enum Windows {
    static func candidates(for pid: pid_t, from windows: [[String: Any]]) -> [WindowCandidate] {
        windows.compactMap { entry in
            guard (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                  let number = entry[kCGWindowNumber as String] as? NSNumber,
                  (entry[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let dictionary = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dictionary),
                  bounds.width > 300, bounds.height > 300 else { return nil }
            return WindowCandidate(windowID: number.uint32Value, bounds: bounds, title: entry[kCGWindowName as String] as? String ?? "")
        }
    }

    /// A single window needs no permission. With several, only the focused one will do: if it cannot be
    /// identified the answer is nil, so the pane hides instead of guessing.
    static func select(_ candidates: [WindowCandidate], focused: FocusedWindow?) -> WindowCandidate? {
        if candidates.count <= 1 { return candidates.first }
        guard let focused else { return nil }
        if let id = focused.windowID, let match = candidates.first(where: { $0.windowID == id }) { return match }
        guard let bounds = focused.bounds else { return nil }
        return candidates.first {
            abs($0.bounds.minX - bounds.minX) < 2 && abs($0.bounds.minY - bounds.minY) < 2
                && abs($0.bounds.width - bounds.width) < 2 && abs($0.bounds.height - bounds.height) < 2
        }
    }

    /// nil without Accessibility permission.
    static func focused(for pid: pid_t) -> FocusedWindow? {
        guard AXIsProcessTrusted() else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value else { return nil }
        let window = unsafeBitCast(value, to: AXUIElement.self)

        func attribute(_ name: String) -> CFTypeRef? {
            var result: CFTypeRef?
            return AXUIElementCopyAttributeValue(window, name as CFString, &result) == .success ? result : nil
        }
        var bounds = CGRect.zero
        let hasBounds = attribute("AXFrame").map { AXValueGetValue(unsafeBitCast($0, to: AXValue.self), .cgRect, &bounds) } == true
        return FocusedWindow(
            windowID: (attribute("AXWindowNumber") as? NSNumber)?.uint32Value,
            bounds: hasBounds ? bounds : nil,
            title: attribute(kAXTitleAttribute) as? String
        )
    }
}
