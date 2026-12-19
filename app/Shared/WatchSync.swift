import Foundation

/// Everything the watch needs to show schedules and refresh them on its own.
/// The phone builds this and ships it over WatchConnectivity; the watch caches it
/// so the list survives the phone being asleep, dead, or overheated.
struct WatchSchedulePayload: Codable, Equatable {
    var schedules: [SaunaSchedule]
    /// saunad's base URL, so the watch can pull `/schedules` directly on home WiFi
    /// without the phone involved at all.
    var saunadURL: String?
    /// When the phone last built this payload.
    var updatedAt: Date
}

/// Shared codec for the WCSession application context. Both sides agree on the key
/// and a JSON-encoded blob, so there's one source of truth for the wire format.
enum WatchSync {
    /// Key under which the JSON-encoded `WatchSchedulePayload` travels in the
    /// WCSession application context.
    static let payloadKey = "sauna.schedulePayload"

    static func encode(_ payload: WatchSchedulePayload) -> [String: Any]? {
        guard let data = try? JSONEncoder().encode(payload) else { return nil }
        return [payloadKey: data]
    }

    static func decode(_ context: [String: Any]) -> WatchSchedulePayload? {
        guard let data = context[payloadKey] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchSchedulePayload.self, from: data)
    }
}
