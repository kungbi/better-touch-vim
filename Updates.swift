import AppKit
import Combine
import Sparkle

/// One controller for the app menu, status item and preferences sheet.
/// Tests and snapshot rendering never start a network check.
@MainActor
final class Updates: ObservableObject {
    static let shared = Updates()
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    @Published private(set) var canCheck = false
    @Published private(set) var automatic = false
    private var controller: SPUStandardUpdaterController?

    private init() {}

    func start() {
        guard controller == nil else { return }
        let service = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        controller = service
        service.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        service.updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automatic)
    }

    func addCheckItem(to menu: NSMenu) {
        let item = menu.addItem(withTitle: "업데이트 확인…",
                                action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)),
                                keyEquivalent: "")
        item.target = controller
    }

    func setAutomatic(_ enabled: Bool) {
        controller?.updater.automaticallyChecksForUpdates = enabled
    }

    func check() {
        guard canCheck else { return }
        controller?.checkForUpdates(nil)
    }
}
