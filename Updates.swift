import AppKit
import Combine
import Sparkle

/// One controller for the app menu, status item and preferences sheet.
/// Tests and snapshot rendering never start a network check.
@MainActor
final class Updates: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = Updates()
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    @Published private(set) var canCheck = false
    @Published private(set) var automatic = false
    @Published private(set) var checking = false
    @Published private(set) var availableVersion: String?
    private var controller: SPUStandardUpdaterController?
    private let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
    private let reminderKey = "Updates.available"

    private override init() { super.init() }

    func start() {
        guard !BetterTouchVim.beta, controller == nil else { return }
        // Restore only a reminder found by Sparkle for this installed build.
        if let build, let saved = UserDefaults.standard.dictionary(forKey: reminderKey),
           saved["build"] as? String == build {
            availableVersion = saved["version"] as? String
        } else {
            UserDefaults.standard.removeObject(forKey: reminderKey)
        }
        let service = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        controller = service
        service.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        service.updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automatic)
        service.updater.publisher(for: \.sessionInProgress)
            .combineLatest($canCheck)
            .map { inProgress, allowed in inProgress && !allowed }
            .removeDuplicates()
            .assign(to: &$checking)
    }

    private func remember(_ version: String?) {
        availableVersion = version
        if let version, let build {
            UserDefaults.standard.set(["build": build, "version": version], forKey: reminderKey)
        } else {
            UserDefaults.standard.removeObject(forKey: reminderKey)
        }
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        remember(item.displayVersionString)
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        remember(nil)
    }

    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice,
                 forUpdate item: SUAppcastItem, state: SPUUserUpdateState) {
        if choice == .skip { remember(nil) }
    }

    func addCheckItem(to menu: NSMenu) {
        guard !BetterTouchVim.beta else { return }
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
