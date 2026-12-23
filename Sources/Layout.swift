import CoreGraphics

let paneWidth: CGFloat = 360
let paneGap: CGFloat = 10
let railSize = CGSize(width: 14, height: 100)

enum DockPreference: String, Codable, CaseIterable {
    case automatic = "auto", left, right

    /// Automatic tries the right first: the left edge of many apps is their own sidebar.
    var sides: [DockSide] {
        switch self {
        case .automatic: [.right, .left]
        case .left: [.left]
        case .right: [.right]
        }
    }
}

enum DockSide { case left, right }

/// Converts a Core Graphics window rectangle (origin top-left) to AppKit screen coordinates (origin bottom-left).
func appKitFrame(for windowBounds: CGRect, displayBounds: CGRect, screenFrame: CGRect) -> CGRect {
    CGRect(
        x: screenFrame.minX + windowBounds.minX - displayBounds.minX,
        y: screenFrame.maxY - (windowBounds.minY - displayBounds.minY) - windowBounds.height,
        width: windowBounds.width,
        height: windowBounds.height
    )
}

/// The pane's frame beside the target, or nil when no allowed side has room. It never covers the target.
func paneFrame(target: CGRect, visibleFrame: CGRect, preference: DockPreference) -> CGRect? {
    let height = max(0, min(target.height, visibleFrame.height))
    let y = min(max(target.maxY - height, visibleFrame.minY), visibleFrame.maxY - height)
    for side in preference.sides {
        let x = side == .left ? target.minX - paneWidth - paneGap : target.maxX + paneGap
        if x >= visibleFrame.minX && x + paneWidth <= visibleFrame.maxX {
            return CGRect(x: x, y: y, width: paneWidth, height: height)
        }
    }
    return nil
}

/// The thin strip shown when the pane is collapsed or does not fit.
func railFrame(target: CGRect, visibleFrame: CGRect, preference: DockPreference) -> CGRect? {
    let y = min(max(target.midY - railSize.height / 2, visibleFrame.minY), visibleFrame.maxY - railSize.height)
    for side in preference.sides {
        let x = side == .left ? target.minX - railSize.width : target.maxX
        if x >= visibleFrame.minX && x + railSize.width <= visibleFrame.maxX {
            return CGRect(origin: CGPoint(x: x, y: y), size: railSize)
        }
    }
    return nil
}
