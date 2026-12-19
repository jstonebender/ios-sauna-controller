import SwiftUI

/// Read-only list of sauna schedules on the watch. Driven entirely by the cached
/// `WatchScheduleStore`, so it shows the last-known schedule even when the phone
/// is unavailable; pull-to-refresh forces a direct fetch from saunad over WiFi.
struct ScheduleListView: View {
    @Environment(WatchScheduleStore.self) private var store

    var body: some View {
        NavigationStack {
            Group {
                if store.schedules.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(store.schedules) { ScheduleRow(schedule: $0) }
                        Section { freshnessFooter }
                    }
                }
            }
            .navigationTitle("Schedule")
            .refreshable { await store.refreshFromSaunad() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar.badge.clock")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("No schedules yet")
                .font(.headline)
            Text("Open Sauna Controller on your iPhone to sync, or connect to home WiFi.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private var freshnessFooter: some View {
        VStack(alignment: .leading, spacing: 2) {
            if store.isRefreshing {
                Label("Refreshing…", systemImage: "arrow.triangle.2.circlepath")
            } else if let t = store.updatedAt {
                Text("Updated \(t.formatted(date: .abbreviated, time: .shortened))")
                if store.lastDirectFetchFailed {
                    Text("Showing last synced")
                }
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
}

private struct ScheduleRow: View {
    let schedule: SaunaSchedule

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(schedule.timeString)
                    .font(.headline)
                if schedule.readyBy {
                    Text("ready")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !schedule.enabled {
                    Image(systemName: "pause.circle")
                        .foregroundStyle(.secondary)
                }
            }
            Text(schedule.repeatSummary)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(schedule.actionSummary)
                .font(.caption2)
                .foregroundStyle(schedule.turnOn ? .orange : .secondary)
        }
        .opacity(schedule.enabled ? 1 : 0.55)
        .padding(.vertical, 2)
    }
}
