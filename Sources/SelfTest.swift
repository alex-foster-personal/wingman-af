import CoreGraphics
import Foundation

/// Rules that can be checked without a window. Each failing rule is named.
func runSelfTest() -> Bool {
    var failures: [String] = []
    func check(_ ok: Bool, _ name: String) { if !ok { failures.append(name) } }

    let screen = CGRect(x: 0, y: 0, width: 2560, height: 1440)
    let converted = appKitFrame(for: CGRect(x: 800, y: 200, width: 1_000, height: 700), displayBounds: screen, screenFrame: screen)
    check(converted == CGRect(x: 800, y: 540, width: 1_000, height: 700), "window coordinates are not flipped")

    let roomy = paneFrame(target: converted, visibleFrame: screen, preference: .automatic)
    check(roomy == CGRect(x: 1_810, y: 540, width: 360, height: 700), "a pane with room on both sides is not on the right")
    check(paneFrame(target: converted, visibleFrame: screen, preference: .left)?.minX == 430, "left preference is ignored")
    let atRightEdge = CGRect(x: 1_500, y: 100, width: 1_060, height: 900)
    check(paneFrame(target: atRightEdge, visibleFrame: screen, preference: .automatic)?.maxX == 1_490, "automatic does not fall back to the left")
    check(paneFrame(target: atRightEdge, visibleFrame: screen, preference: .right) == nil, "a forced side is not honoured")
    check(paneFrame(target: screen, visibleFrame: screen, preference: .automatic) == nil, "a pane covers a full-screen window")
    check(railFrame(target: screen, visibleFrame: screen, preference: .automatic) == nil, "a rail covers a full-screen window")
    check(paneFrame(target: CGRect(x: 100, y: -200, width: 800, height: 2_000), visibleFrame: screen, preference: .automatic)?.height == 1_440, "a pane leaves the screen")
    for preference in DockPreference.allCases {
        for window in [converted, atRightEdge, CGRect(x: 0, y: 0, width: 900, height: 600)] {
            for frame in [paneFrame(target: window, visibleFrame: screen, preference: preference), railFrame(target: window, visibleFrame: screen, preference: preference)].compactMap({ $0 }) {
                let shared = frame.intersection(window)
                check(shared.isNull || shared.width == 0 || shared.height == 0, "\(preference) covers the window")
                check(screen.contains(frame), "\(preference) leaves the screen")
            }
        }
    }

    let big = WindowCandidate(windowID: 101, bounds: CGRect(x: 0, y: 0, width: 1_400, height: 900), title: "Big")
    let small = WindowCandidate(windowID: 202, bounds: CGRect(x: 1_500, y: 60, width: 700, height: 600), title: "Small")
    check(Windows.select([big, small], focused: FocusedWindow(windowID: 202, bounds: nil, title: nil))?.windowID == 202, "focus by id is ignored")
    check(Windows.select([big, small], focused: FocusedWindow(windowID: nil, bounds: small.bounds, title: nil))?.windowID == 202, "focus by frame is ignored")
    check(Windows.select([big, small], focused: nil) == nil, "one of several windows is guessed")
    check(Windows.select([small], focused: nil)?.windowID == 202, "a single window needs permission")
    check(Windows.select([], focused: nil) == nil, "a window is invented")

    func entry(pid: Int, layer: Int, width: Int) -> [String: Any] {
        [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowNumber as String: NSNumber(value: 1),
         kCGWindowLayer as String: NSNumber(value: layer), kCGWindowBounds as String: ["X": 0, "Y": 0, "Width": width, "Height": 500] as NSDictionary]
    }
    check(Windows.candidates(for: 7, from: [entry(pid: 7, layer: 0, width: 500)]).count == 1, "a normal window is dropped")
    check(Windows.candidates(for: 7, from: [entry(pid: 8, layer: 0, width: 500), entry(pid: 7, layer: 3, width: 500), entry(pid: 7, layer: 0, width: 100)]).isEmpty,
          "another app's window, an overlay or a tiny window is followed")

    var settings = Settings()
    check(settings.allows("com.openai.codex") && !settings.allows("com.example.editor") && !settings.allows(nil), "wrong default apps")
    settings.setAllowed("com.example.editor", true)
    settings.setAllowed("COM.example.EDITOR", true)
    check(settings.allowedApps.count == 2 && settings.allows("com.example.editor"), "an app is listed twice")
    settings.setAllowed("com.example.editor", false)
    check(!settings.allows("com.example.editor"), "a removed app is still allowed")

    failures.forEach { print("FAIL: " + $0) }
    print(failures.isEmpty ? "self-test: passed" : "self-test: failed")
    return failures.isEmpty
}
