import Foundation
import Observation

/// The watch's view of the sauna schedule. Three layers of resilience so the list
/// is basically always on the wrist:
///   1. A local cache (persisted) — shows the last-known schedule even with the phone dead.
///   2. `apply(_:)` — the phone relays the authoritative list via WatchConnectivity.
///   3. `refreshFromSaunad()` — pulls saunad's open `/schedules` directly over home WiFi,
///      no phone needed. Falls back silently to the cache on any failure.
@MainActor
@Observable
final class WatchScheduleStore {
    private(set) var schedules: [SaunaSchedule] = []
    private(set) var saunadURL: String?
    private(set) var updatedAt: Date?
    private(set) var isRefreshing = false
    /// A direct fetch was attempted and failed (so the view can hint "showing last synced").
    private(set) var lastDirectFetchFailed = false

    private static let kSchedules = "watch.schedules"
    private static let kURL = "watch.saunadURL"
    private static let kUpdatedAt = "watch.updatedAt"

    init() { loadCache() }

    private func loadCache() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: Self.kSchedules),
           let decoded = try? JSONDecoder().decode([SaunaSchedule].self, from: data) {
            schedules = decoded
        }
        saunadURL = d.string(forKey: Self.kURL)
        if let t = d.object(forKey: Self.kUpdatedAt) as? Double {
            updatedAt = Date(timeIntervalSince1970: t)
        }
    }

    /// Apply a payload relayed from the phone. The phone is authoritative, so take it.
    func apply(_ payload: WatchSchedulePayload) {
        schedules = payload.schedules.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        if let u = payload.saunadURL, !u.isEmpty { saunadURL = u }
        updatedAt = payload.updatedAt
        lastDirectFetchFailed = false
        persist()
    }

    /// Pull `/schedules` straight from saunad (open endpoint, no API key). Works on home
    /// WiFi independent of the phone; leaves the cached list untouched on any failure.
    func refreshFromSaunad() async {
        guard let urlString = saunadURL,
              let base = URL(string: urlString) else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            var req = URLRequest(url: base.appendingPathComponent("schedules"))
            req.timeoutInterval = 6
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                lastDirectFetchFailed = true
                return
            }
            let decoded = try JSONDecoder().decode(SaunadSchedulesResponse.self, from: data)
            schedules = decoded.schedules
                .map { $0.toSchedule() }
                .sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
            updatedAt = Date()
            lastDirectFetchFailed = false
            persist()
        } catch {
            lastDirectFetchFailed = true
        }
    }

    private func persist() {
        let d = UserDefaults.standard
        if let data = try? JSONEncoder().encode(schedules) {
            d.set(data, forKey: Self.kSchedules)
        }
        d.set(saunadURL, forKey: Self.kURL)
        d.set(updatedAt?.timeIntervalSince1970, forKey: Self.kUpdatedAt)
    }
}
