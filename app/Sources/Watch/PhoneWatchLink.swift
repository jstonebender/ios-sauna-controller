#if canImport(WatchConnectivity)
import Foundation
import WatchConnectivity

/// Phone side of the watch companion: ships the current schedule list (and saunad's
/// URL) to the watch via the WCSession *application context* — a coalesced,
/// latest-value channel that the watch picks up on its next launch or wake, even
/// if the phone was asleep when it changed. The watch caches it, so the schedule
/// stays visible on the wrist when the phone is dead/overheated.
@MainActor
final class PhoneWatchLink: NSObject {
    static let shared = PhoneWatchLink()

    /// Held until the session finishes activating, then flushed.
    private var pending: WatchSchedulePayload?

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Touch the singleton so it activates early (call once at launch).
    func activate() {}

    /// Push the latest schedules + saunad URL to the watch. Safe to call often —
    /// WatchConnectivity coalesces application-context updates to the newest one.
    func sync(schedules: [SaunaSchedule], saunadURL: String?) {
        send(WatchSchedulePayload(schedules: schedules,
                                  saunadURL: saunadURL,
                                  updatedAt: Date()))
    }

    private func send(_ payload: WatchSchedulePayload) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { pending = payload; return }
        guard let context = WatchSync.encode(payload) else { return }
        try? session.updateApplicationContext(context)
    }
}

extension PhoneWatchLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in
            if activationState == .activated, let p = self.pending {
                self.pending = nil
                self.send(p)
            }
        }
    }

    // iOS-only lifecycle: re-activate so the next paired watch keeps syncing.
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
#endif
