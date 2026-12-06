import SwiftUI

public struct WatchSettingsView: View {
    @ObservedObject var engine: StandPulseEngine
    let onTestAlert: () -> Void

    public init(engine: StandPulseEngine, onTestAlert: @escaping () -> Void) {
        self.engine = engine
        self.onTestAlert = onTestAlert
    }

    public var body: some View {
        List {
            Section {
                NavigationLink {
                    CrownMinutePickerView(
                        title: "Sit interval",
                        value: binding(\.sitIntervalMinutes),
                        range: 5...120,
                        step: 5,
                        presets: [15, 30, 45, 60, 90],
                        unitLabel: engine.settings.quickTestMode ? "sec" : "min",
                        accent: StandPulsePalette.mint
                    )
                } label: {
                    settingsRow(
                        icon: "clock",
                        title: "Sit interval",
                        value: engine.settings.sitIntervalFormatted
                    )
                }

                NavigationLink {
                    CrownMinutePickerView(
                        title: "Stand duration",
                        value: binding(\.standDurationMinutes),
                        range: 1...30,
                        step: 1,
                        presets: [2, 5, 10, 15],
                        unitLabel: engine.settings.quickTestMode ? "sec" : "min",
                        accent: StandPulsePalette.mint
                    )
                } label: {
                    settingsRow(
                        icon: "figure.stand",
                        title: "Stand duration",
                        value: engine.settings.standDurationFormatted
                    )
                }

                NavigationLink {
                    SnoozeSettingsView(
                        snoozeMinutes: binding(\.snoozeDurationMinutes),
                        maxSnoozes: binding(\.maxSnoozes),
                        quickTestMode: engine.settings.quickTestMode
                    )
                } label: {
                    settingsRow(
                        icon: "alarm",
                        title: "Snooze",
                        value: engine.settings.snoozeDurationFormatted
                    )
                }

                NavigationLink {
                    AlertModePickerView(
                        mode: binding(\.alertMode),
                        onTestAlert: onTestAlert
                    )
                } label: {
                    settingsRow(
                        icon: "bell",
                        title: "Alert",
                        value: engine.settings.alertMode.title
                    )
                }

                NavigationLink {
                    WatchActiveHoursView(engine: engine)
                } label: {
                    settingsRow(
                        icon: "calendar",
                        title: "Active hours",
                        value: engine.settings.activeHoursFormatted
                    )
                }
            }

            Section("Behavior") {
                Toggle(isOn: binding(\.autoDetectStandUp)) {
                    Label("Auto-detect stand", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(.caption, design: .rounded))
                }
                .tint(StandPulsePalette.mint)

                if engine.settings.autoDetectStandUp {
                    NavigationLink {
                        SensitivityPickerView(sensitivity: binding(\.detectionSensitivity))
                    } label: {
                        settingsRow(
                            icon: "waveform.path.ecg",
                            title: "Sensitivity",
                            value: engine.settings.detectionSensitivity.title
                        )
                    }
                }

                Toggle(isOn: binding(\.autoStartNextSit)) {
                    Label("Auto-next sit", systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(.caption, design: .rounded))
                }
                .tint(StandPulsePalette.mint)

                NavigationLink {
                    CrownMinutePickerView(
                        title: "Daily goal",
                        value: binding(\.dailyStandGoal),
                        range: 1...24,
                        step: 1,
                        presets: [6, 8, 10, 12],
                        unitLabel: "stands",
                        accent: StandPulsePalette.mint
                    )
                } label: {
                    settingsRow(
                        icon: "target",
                        title: "Daily goal",
                        value: "\(engine.settings.dailyStandGoal)"
                    )
                }
            }

            Section("Quick Test & Simulator") {
                Toggle(isOn: binding(\.quickTestMode)) {
                    Label("Seconds test mode", systemImage: "bolt.fill")
                        .font(.system(.caption, design: .rounded))
                }
                .tint(StandPulsePalette.amber)

                Button {
                    engine.triggerReminderNow()
                } label: {
                    Label("Trigger Reminder Now", systemImage: "bell.badge.fill")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(StandPulsePalette.amber)
                }

                if engine.snapshot.phase.isDetectionActive {
                    Button {
                        engine.simulateStandUpDetection()
                    } label: {
                        Label("Simulate Stand Up", systemImage: "figure.stand")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(StandPulsePalette.mint)
                    }
                }

                Button(role: .destructive) {
                    engine.resetToIdle()
                } label: {
                    Label("Reset Timer", systemImage: "arrow.counterclockwise")
                        .font(.system(.caption, design: .rounded))
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func settingsRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 18)

            Text(title)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            Text(value)
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(StandPulsePalette.secondaryText)
                .lineLimit(1)
        }
    }

    private func binding<T>(_ keyPath: WritableKeyPath<StandPulseSettings, T>) -> Binding<T> {
        Binding(
            get: { engine.settings[keyPath: keyPath] },
            set: { newValue in
                var updated = engine.settings
                updated[keyPath: keyPath] = newValue
                engine.updateSettings(updated)
            }
        )
    }
}
