import Foundation
import Observation
import Sparkle

/// New versions of the app, built by GitHub after every push. Sparkle finds, checks and installs them;
/// this class only tells it what the person chose and tells `UpdateBanner` what to show.
@Observable @MainActor
final class Updates: NSObject, SPUUserDriver {
    static let shared = Updates()

    enum State: Equatable {
        case none, ready, failed
        /// how much is done, from 0 to 1
        case working(Double)
    }

    private(set) var state = State.none
    /// the answer to "Check for updates", or why there are none
    private(set) var note = ""

    @ObservationIgnored private var updater: SPUUpdater?
    @ObservationIgnored private var answer: ((SPUUserUpdateChoice) -> Void)?
    /// "Try again" was pressed, so the version that is found needs no second question
    @ObservationIgnored private var agreed = false
    @ObservationIgnored private var checked = Date.distantPast
    @ObservationIgnored private var expected: UInt64 = 0
    @ObservationIgnored private var received: UInt64 = 0

    /// Without the public key (see `make key`) there is nothing to check an update with.
    func start() {
        guard updater == nil else { return }
        guard let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String, !key.isEmpty else {
            note = "Updates are off, this build has no key"
            return
        }
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        do {
            try updater.start()
            self.updater = updater
            check()
        } catch {
            NSLog("Updates do not work: %@", error.localizedDescription)
            note = "Updates do not work: " + error.localizedDescription
        }
    }

    /// Quietly, at most once a minute: called whenever the app comes to the front.
    func check() {
        guard let updater, !updater.sessionInProgress, Date.now.timeIntervalSince(checked) > 60 else { return }
        checked = .now
        updater.checkForUpdatesInBackground()
    }

    /// Asked by the person, so it always says something.
    func checkNow() {
        guard let updater, !updater.sessionInProgress else { return }
        checked = .now
        note = "Checking"
        updater.checkForUpdates()
    }

    func install() {
        if let answer {
            self.answer = nil
            state = .working(0)
            answer(.install)
        } else {
            agreed = true
            state = .working(0)
            updater?.checkForUpdates()
        }
    }

    /// It is offered again at the next check.
    func later() {
        let answer = answer
        self.answer = nil
        state = .none
        answer?(.dismiss)
    }

    // MARK: what Sparkle says

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping @Sendable (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping @Sendable (SPUUserUpdateChoice) -> Void) {
        note = ""
        if agreed {
            agreed = false
            reply(.install)
        } else {
            answer = reply
            self.state = .ready
        }
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        (expected, received) = (0, 0)
        state = .working(0)
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) { expected = expectedContentLength }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        received += length
        if expected > 0 { state = .working(min(Double(received) / Double(expected), 1) * 0.8) }
    }

    func showDownloadDidStartExtractingUpdate() { state = .working(0.8) }
    func showExtractionReceivedProgress(_ progress: Double) { state = .working(0.8 + progress * 0.2) }
    func showReady(toInstallAndRelaunch reply: @escaping @Sendable (SPUUserUpdateChoice) -> Void) { reply(.install) }
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) { state = .working(1) }

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        agreed = false
        state = .none
        note = "This is the newest version"
        acknowledgement()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        NSLog("The update failed: %@", error.localizedDescription)
        agreed = false
        note = error.localizedDescription
        state = .failed
        acknowledgement()
    }

    /// Also called after an error, which has to stay on the screen.
    func dismissUpdateInstallation() {
        answer = nil
        if state != .failed { state = .none }
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {}
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
}
