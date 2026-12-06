import SwiftUI

public struct CrownMinutePickerView: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let presets: [Int]
    let unitLabel: String
    let accent: Color

    @State private var crownValue: Double = 0

    public var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("\(value)")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .focusable(true)
                    .digitalCrownRotation(
                        $crownValue,
                        from: Double(range.lowerBound),
                        through: Double(range.upperBound),
                        by: Double(step),
                        sensitivity: .medium,
                        isContinuous: false,
                        isHapticFeedbackEnabled: true
                    )
                    .onChange(of: crownValue) { _, newVal in
                        let snapped = Int((newVal / Double(step)).rounded()) * step
                        value = min(max(snapped, range.lowerBound), range.upperBound)
                    }

                Text(unitLabel)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(StandPulsePalette.secondaryText)

                HStack(spacing: 12) {
                    Button {
                        value = max(range.lowerBound, value - step)
                        crownValue = Double(value)
                    } label: {
                        Image(systemName: "minus")
                            .frame(width: 36, height: 32)
                            .background(StandPulsePalette.buttonSurface)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        value = min(range.upperBound, value + step)
                        crownValue = Double(value)
                    } label: {
                        Image(systemName: "plus")
                            .frame(width: 36, height: 32)
                            .background(StandPulsePalette.buttonSurface)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 46))], spacing: 6) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            value = preset
                            crownValue = Double(preset)
                        } label: {
                            Text("\(preset)")
                                .font(.system(.caption2, design: .rounded).weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(value == preset ? accent.opacity(0.28) : StandPulsePalette.buttonSurface)
                                .foregroundStyle(value == preset ? accent : .white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 6)
        }
        .navigationTitle(title)
        .onAppear {
            crownValue = Double(value)
        }
    }
}

public struct SnoozeSettingsView: View {
    @Binding var snoozeMinutes: Int
    @Binding var maxSnoozes: Int
    let quickTestMode: Bool

    public var body: some View {
        List {
            Section("Snooze length") {
                ForEach([1, 3, 5, 10, 15], id: \.self) { mins in
                    Button {
                        snoozeMinutes = mins
                    } label: {
                        HStack {
                            Text(quickTestMode ? "\(max(5, mins * 2)) sec" : "\(mins) min")
                                .font(.system(.caption, design: .rounded))
                            Spacer()
                            if snoozeMinutes == mins {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(StandPulsePalette.amber)
                            }
                        }
                    }
                }
            }

            Section("Max nudges") {
                ForEach([1, 2, 3, 5, 0], id: \.self) { limit in
                    Button {
                        maxSnoozes = limit
                    } label: {
                        HStack {
                            Text(limit == 0 ? "Unlimited" : "\(limit) nudges")
                                .font(.system(.caption, design: .rounded))
                            Spacer()
                            if maxSnoozes == limit {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(StandPulsePalette.amber)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Snooze")
    }
}

public struct AlertModePickerView: View {
    @Binding var mode: AlertMode
    let onTestAlert: () -> Void

    public var body: some View {
        List {
            Section("When timer ends") {
                ForEach(AlertMode.allCases) { option in
                    Button {
                        mode = option
                    } label: {
                        HStack {
                            Label(option.title, systemImage: option.symbolName)
                                .font(.system(.caption, design: .rounded))
                            Spacer()
                            if mode == option {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(StandPulsePalette.mint)
                            }
                        }
                    }
                }
            }

            Section {
                Button {
                    onTestAlert()
                } label: {
                    Label("Test Alert", systemImage: "play.circle.fill")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(StandPulsePalette.mint)
                }
            } footer: {
                Text("Respects Apple Watch Silent Mode for system notifications.")
                    .font(.system(size: 10, design: .rounded))
            }
        }
        .navigationTitle("Alert")
    }
}

public struct SensitivityPickerView: View {
    @Binding var sensitivity: DetectionSensitivity

    public var body: some View {
        List {
            ForEach(DetectionSensitivity.allCases) { option in
                Button {
                    sensitivity = option
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(option.title)
                                .font(.system(.caption, design: .rounded).weight(.semibold))
                            Spacer()
                            if sensitivity == option {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(StandPulsePalette.mint)
                            }
                        }
                        Text(option.summary)
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                }
            }
        }
        .navigationTitle("Sensitivity")
    }
}

public struct WatchActiveHoursView: View {
    @ObservedObject var engine: StandPulseEngine

    public var body: some View {
        List {
            Toggle(isOn: binding(\.activeHoursEnabled)) {
                Text("Enable schedule")
                    .font(.system(.caption, design: .rounded))
            }
            .tint(StandPulsePalette.mint)

            if engine.settings.activeHoursEnabled {
                Section("Window") {
                    Stepper(value: binding(\.activeStartHour), in: 0...23) {
                        Text("Start: \(StandPulseSettings.formatHourMinute(hour: engine.settings.activeStartHour, minute: 0))")
                            .font(.system(.caption2, design: .rounded))
                    }
                    Stepper(value: binding(\.activeEndHour), in: 0...23) {
                        Text("End: \(StandPulseSettings.formatHourMinute(hour: engine.settings.activeEndHour, minute: 0))")
                            .font(.system(.caption2, design: .rounded))
                    }
                }

                Section("Presets") {
                    Button("Workday (9 AM–6 PM)") {
                        applyWindow(start: 9, end: 18, days: [2, 3, 4, 5, 6])
                    }
                    Button("Full Day (8 AM–10 PM)") {
                        applyWindow(start: 8, end: 22, days: [1, 2, 3, 4, 5, 6, 7])
                    }
                }
            }
        }
        .navigationTitle("Active hours")
    }

    private func applyWindow(start: Int, end: Int, days: Set<Int>) {
        var updated = engine.settings
        updated.activeHoursEnabled = true
        updated.activeStartHour = start
        updated.activeStartMinute = 0
        updated.activeEndHour = end
        updated.activeEndMinute = 0
        updated.activeWeekdays = days
        engine.updateSettings(updated)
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
