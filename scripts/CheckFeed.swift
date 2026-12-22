import AppKit
import Sparkle

// Read the feed through Sparkle's normal validation path without installing anything.
@main @MainActor
final class CheckFeed: NSObject, SPUUpdaterDelegate {
    var received = false

    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) {
        let expected = CommandLine.arguments[2]
        guard appcast.items.contains(where: { $0.versionString == expected && $0.fileURL?.scheme == "https" }) else {
            print("Feed does not contain build", expected)
            exit(2)
        }
        received = true
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        print("Found", item.displayVersionString, item.versionString, item.fileURL?.absoluteString ?? "")
        exit(received && item.versionString == CommandLine.arguments[2] && CommandLine.arguments[3] == "new" ? 0 : 3)
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        print("No newer build", error.localizedDescription)
        exit(received && CommandLine.arguments[3] == "current" ? 0 : 4)
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        print("Check failed", error as NSError)
        exit(5)
    }

    static func main() throws {
        let _ = NSApplication.shared
        guard CommandLine.arguments.count == 4,
              let host = Bundle(url: URL(fileURLWithPath: CommandLine.arguments[1])) else { exit(1) }
        let driver = SPUStandardUserDriver(hostBundle: host, delegate: nil)
        let delegate = CheckFeed()
        let updater = SPUUpdater(hostBundle: host, applicationBundle: host, userDriver: driver, delegate: delegate)
        try updater.start()
        updater.checkForUpdateInformation()
        withExtendedLifetime((updater, delegate)) { RunLoop.main.run(until: Date().addingTimeInterval(25)) }
        print("Sparkle timed out.")
        exit(6)
    }
}
