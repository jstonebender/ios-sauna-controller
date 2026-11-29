import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SaunaStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var testing = false
    @State private var testResult: String?

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Address") {
                        TextField("http://your-pi-ip:8765", text: $settings.baseURL)
                            .multilineTextAlignment(.trailing).textInputAutocapitalization(.never)
                            .autocorrectionDisabled().keyboardType(.URL)
                    }
                    LabeledContent("API key") {
                        SecureField("required for control", text: $settings.apiKey)
                            .multilineTextAlignment(.trailing)
                    }
                    Button { test() } label: {
                        HStack { Text("Test connection"); Spacer()
                            if testing { ProgressView() } }
                    }
                    if let r = testResult {
                        Text(r).font(.footnote).foregroundStyle(
                            r.hasPrefix("✓") ? .green : (r.hasPrefix("⚠") ? Theme.ember : Theme.emberHot))
                    }
                } header: { Text("saunad bridge") } footer: {
                    Text("Reads (temperature) are open; controlling the sauna needs the API key. Reach it away from home via Tailscale.")
                }

                Section("Now") {
                    LabeledContent("Connection", value: store.reachable ? "Connected" : "Offline")
                    if let t = store.state.currentTempF { LabeledContent("Current", value: "\(t)°F") }
                    LabeledContent("Power", value: store.state.power ? "On" : "Off")
                    LabeledContent("Heater", value: store.state.heater ? "On" : "Off")
                }

                Section {
                    Stepper("Target \(settings.defaultTargetF)°F", value: $settings.defaultTargetF, in: 86...170)
                    Picker("Timer", selection: $settings.defaultTimerMin) {
                        Text("None").tag(0)
                        ForEach(settings.timerPresets, id: \.self) { m in Text("\(m) min").tag(m) }
                    }
                    Picker("Light", selection: $settings.defaultLightColor) {
                        ForEach(ChromaPalette.solids, id: \.value) { c in Text(c.name).tag(c.value) }
                    }
                    Toggle("Change light when timer ends", isOn: $settings.defaultTimerEndAction.changeLight)
                    if settings.defaultTimerEndAction.changeLight {
                        Picker("End light", selection: $settings.defaultTimerEndAction.color) {
                            ForEach(ChromaPalette.solids, id: \.value) { c in Text(c.name).tag(c.value) }
                        }
                    }
                    Stepper(settings.defaultTimerEndAction.powerOffDelayMin > 0
                            ? "Power off after \(settings.defaultTimerEndAction.powerOffDelayMin) min"
                            : "Power off immediately",
                            value: $settings.defaultTimerEndAction.powerOffDelayMin, in: 0...60)
                } header: { Text("Default when starting") } footer: {
                    Text("Target applies on Start Heating; timer, light and the timer-end action also on Get In. At timer end the heat stops; the light optionally changes, power stays on for the delay (lights on, so you’re not left in the dark), then it powers off.")
                }

                Section {
                    Toggle("Auto Get In when I shorten the timer", isOn: $settings.autoGetInOnTimer)
                    Toggle("Auto step-out at timer end", isOn: $settings.autoEndSessionAtTimerEnd)
                } header: { Text("Session") } footer: {
                    Text("Auto Get In: when the cabin's at temp and you shorten the running timer (your “I'm in” move), the session starts itself — no need to tap Get In. Auto step-out: when the heat timer ends, the session closes and logs to Health, so a forgotten Get Out never records a multi-hour session. Power and lights follow your timer end-action.")
                }

                Section {
                    Toggle("Confirm Start / Stop & Get In / Out", isOn: $settings.confirmActions)
                } footer: {
                    Text("Ask for a tap-to-confirm before heating starts or stops and before getting in or out — so an accidental tap can’t kill a running session.")
                }

                Section {
                    NavigationLink {
                        TimerDurationsView()
                    } label: { Label("Timer durations", systemImage: "timer") }
                }

                Section {
                    NavigationLink {
                        LogView().navigationTitle("Log")
                    } label: { Label("Session log", systemImage: "list.bullet.rectangle.portrait") }
                    NavigationLink {
                        LogsView()
                    } label: { Label("saunad logs", systemImage: "terminal") }
                    #if DEBUG
                    NavigationLink {
                        DebugView().navigationTitle("Debug").navigationBarTitleDisplayMode(.inline)
                    } label: { Label("Debug", systemImage: "ladybug.fill") }
                    #endif
                }

                Section { LabeledContent("Sauna Controller", value: "1.0") }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }

    private func test() {
        testing = true; testResult = nil
        Task {
            await store.refresh()
            testing = false
            // Two hops: phone→bridge (reachable) and bridge→sauna (state.online). A healthy
            // bridge that can't see the heater (e.g. the sauna moved to a new DHCP IP) now
            // reads as "sauna offline" instead of a misleading plain "Connected".
            if !store.reachable {
                testResult = "✗ \(store.lastError ?? "bridge unreachable")"
            } else if store.state.online {
                testResult = "✓ Bridge + sauna connected"
            } else {
                testResult = "⚠ Bridge OK · sauna offline (check sauna power / Wi-Fi)"
            }
        }
    }
}

/// Edit the quick-pick minute durations shown in the Timer dropdown.
struct TimerDurationsView: View {
    @Environment(AppSettings.self) private var settings
    @State private var newValue = 30

    var body: some View {
        @Bindable var settings = settings
        List {
            Section {
                ForEach(settings.timerPresets, id: \.self) { m in
                    HStack {
                        Text("\(m) min")
                        Spacer()
                        Button(role: .destructive) {
                            settings.timerPresets.removeAll { $0 == m }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(Theme.emberHot)
                                .imageScale(.large)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Delete \(m) minutes")
                    }
                }
                .onDelete { settings.timerPresets.remove(atOffsets: $0) }
                if settings.timerPresets.isEmpty {
                    Text("No durations — add one below.")
                        .foregroundStyle(Theme.textTertiary)
                }
            } header: { Text("Durations") } footer: {
                Text("Tap the minus to remove (or swipe). Kept in ascending order. Quick picks in the Timer dropdown — the FD-5 caps a running timer at 90 minutes.")
            }

            Section("Add a duration") {
                // 2, then 5, then by 5 (2, 5, 10, 15 … 90) — 2 min is handy for testing.
                Stepper("\(newValue) min") {
                    newValue = newValue < 5 ? 5 : min(90, newValue + 5)
                } onDecrement: {
                    newValue = newValue <= 5 ? 2 : newValue - 5
                }
                Button("Add") {
                    guard !settings.timerPresets.contains(newValue) else { return }
                    settings.timerPresets = (settings.timerPresets + [newValue]).sorted()
                }
            }

            Section {
                Button("Reset to defaults") { settings.timerPresets = AppSettings.defaultPresets }
            }
        }
        .onAppear { settings.timerPresets = settings.timerPresets.sorted() }
        .navigationTitle("Timer durations")
        .navigationBarTitleDisplayMode(.inline)
    }
}
