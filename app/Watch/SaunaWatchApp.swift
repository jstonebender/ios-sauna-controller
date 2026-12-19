import SwiftUI

@main
struct SaunaWatchApp: App {
    @State private var store: WatchScheduleStore
    @State private var link: WatchPhoneLink

    init() {
        let s = WatchScheduleStore()
        _store = State(initialValue: s)
        _link = State(initialValue: WatchPhoneLink(store: s))
    }

    var body: some Scene {
        WindowGroup {
            ScheduleListView()
                .environment(store)
                .tint(.orange)
                .task {
                    // On appear, try a direct refresh from saunad (works on home WiFi,
                    // phone or no phone). Harmless no-op until the phone has shared the URL.
                    await store.refreshFromSaunad()
                }
        }
    }
}
