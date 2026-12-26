import AppKit
import ApplicationServices

// In Mission Control the AX element under the pointer belongs to the overview.
// Resolve the preview's window number, never the title or the window behind it.
enum MissionControl {
    enum Hit: Equatable {
        case desktop, blocked, preview(CGWindowID)
    }

    struct Tile {
        let frame: CGRect
        let number: CGWindowID?  // nil for Spaces, unrecognized controls and missing IDs
    }

    enum Layout {
        case desktop, unavailable, overview([Tile])

        func hit(at point: CGPoint) -> Hit {
            switch self {
            case .desktop: return .desktop
            case .unavailable: return .blocked
            case let .overview(tiles):
                var target: CGWindowID?
                for tile in tiles where tile.frame.contains(point) {
                    guard target == nil, let id = tile.number, id > 0 else { return .blocked }
                    target = id
                }
                return target.map(Hit.preview) ?? .blocked
            }
        }
    }

    // Start reading on button down, off the event-tap thread. Deliver in order
    // even for a quick click. Reject a changed layout when the button comes up.
    final class Press {
        private static let queue = DispatchQueue(label: "local.vimtouch.overview", qos: .userInitiated)
        // Both the event tap and completion callbacks run on the main thread.
        // A nil hit means the AX query is still in flight.
        private(set) var first: Hit?
        private var completion: ((Hit) -> Void)?

        init(at point: CGPoint) {
            Self.queue.async {
                let hit = layout().hit(at: point)
                DispatchQueue.main.async {
                    self.first = hit
                    self.completion?(hit)
                    self.completion = nil
                }
            }
        }

        func finish(_ completion: @escaping (Hit) -> Void) {
            if let first {
                // Never execute a window action inside a tap callback.
                DispatchQueue.main.async { completion(first) }
            } else {
                self.completion = completion
            }
        }
    }

    private static func read(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        guard let p = read(element, kAXPositionAttribute), let s = read(element, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
              AXValueGetValue(s as! AXValue, .cgSize, &size),
              origin.x.isFinite, origin.y.isFinite, size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0 else { return nil }
        return CGRect(origin: origin, size: size)
    }

    // A display can be a root group (WindowManager) or nested under mc (Dock).
    static func layout() -> Layout {
        var tiles: [Tile] = []
        var overview = false
        var hostCount = 0

        func collect(_ node: AXUIElement, _ depth: Int) -> Bool {
            guard depth < 8 else { return false }
            let name = read(node, kAXIdentifierAttribute) as? String ?? ""
            if name.hasPrefix("mc.spaces") {
                if let area = frame(node) { tiles.append(Tile(frame: area, number: nil)) }
                return true // never descend into desktop and full-screen thumbnails
            }
            guard let role = read(node, kAXRoleAttribute) as? String else { return false }
            if role == kAXButtonRole {
                guard let bounds = frame(node) else { return false }
                let raw = read(node, "wid")
                let id = (raw as? NSNumber).flatMap { UInt32(exactly: $0.int64Value) }
                    ?? (raw as? String).flatMap { UInt32($0) }
                tiles.append(Tile(frame: bounds, number: id))
                return true
            }
            if role != kAXGroupRole && role != kAXListRole { return true }
            guard let children = read(node, kAXChildrenAttribute) as? [AXUIElement] else { return false }
            return children.allSatisfy { collect($0, depth + 1) }
        }

        for bundle in ["com.apple.WindowManager", "com.apple.dock"] {
            for host in NSRunningApplication.runningApplications(withBundleIdentifier: bundle) where !host.isTerminated {
                hostCount += 1
                let app = AXUIElementCreateApplication(host.processIdentifier)
                AXUIElementSetMessagingTimeout(app, 0.15)
                guard let roots = read(app, kAXChildrenAttribute) as? [AXUIElement] else { return .unavailable }
                for root in roots {
                    let name = read(root, kAXIdentifierAttribute) as? String ?? ""
                    guard name == "mc" || name.hasPrefix("mc.") else { continue }
                    overview = true
                    guard collect(root, 0) else { return .unavailable }
                }
            }
        }
        if hostCount == 0 { return .unavailable }
        return overview ? .overview(tiles) : .desktop
    }

    // AXWindows does not expose a public numeric window ID on all macOS versions.
    // Keep the optional symbol isolated. If it goes away, never guess a target.
    private typealias WindowNumber = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
    private static let getNumber: WindowNumber? = {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow") else { return nil }
        return unsafeBitCast(symbol, to: WindowNumber.self)
    }()

    static func number(of window: AXUIElement) -> CGWindowID? {
        var id: CGWindowID = 0
        guard getNumber?(window, &id) == .success, id != 0 else { return nil }
        return id
    }

    static func window(for id: CGWindowID) -> AXUIElement? {
        guard id > 0,
              let rows = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String:Any]],
              rows.count == 1, let row = rows.first,
              row[kCGWindowNumber as String] as? UInt32 == id,
              row[kCGWindowLayer as String] as? Int == 0,
              let pid = row[kCGWindowOwnerPID as String] as? Int32, pid > 0,
              pid != ProcessInfo.processInfo.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        guard let windows = read(app, kAXWindowsAttribute) as? [AXUIElement] else { return nil }
        let matches = windows.filter { number(of: $0) == id }
        guard matches.count == 1, let window = matches.first else { return nil }
        var owner: pid_t = 0
        guard AXUIElementGetPid(window, &owner) == .success, owner == pid else { return nil }
        return window
    }
}
