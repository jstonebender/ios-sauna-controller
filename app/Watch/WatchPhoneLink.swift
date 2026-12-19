#if canImport(WatchConnectivity)
import Foundation
import WatchConnectivity

/// Watch side of the companion: receives the schedule payload the phone sets as the
/// WCSession application context (on launch and whenever the phone pushes an update)
/// and hands it to the store, which caches it.
@MainActor
final class WatchPhoneLink: NSObject {
    private let store: WatchScheduleStore

    init(store: WatchScheduleStore) {
        self.store = store
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func apply(_ payload: WatchSchedulePayload) {
        store.apply(payload)
    }
}

extension WatchPhoneLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        // Pick up whatever the phone last set, even if we missed the live push.
        // Decode here (off the main actor) so only the Sendable payload crosses over.
        guard let payload = WatchSync.decode(session.receivedApplicationContext) else { return }
        Task { @MainActor in self.apply(payload) }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let payload = WatchSync.decode(applicationContext) else { return }
        Task { @MainActor in self.apply(payload) }
    }

    #if os(iOS)
    // Required by WCSessionDelegate on iOS; unused on the watch side but kept so this
    // type conforms whichever SDK type-checks it.
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #endif
}
#endif
