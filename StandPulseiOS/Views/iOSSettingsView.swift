import SwiftUI

public struct iOSSettingsView: View {
    @ObservedObject var controller: StandPulseiOSController
    @ObservedObject private var engine: StandPulseEngine

    public init(controller: StandPulseiOSController) {
        self.controller = controller
        self._engine = ObservedObject(wrappedValue: controller.engine)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Intervals") {
                    Stepper(value: binding(\.sitIntervalMinutes), in: 5...120, step: 5) {
                        HStack {
                            Label("Sit interval", systemImage: "clock")
                            Spacer()
                            Text(engine.settings.sitIntervalFormatted)
                                .foregroundStyle(StandPulsePalette.mint)
                        }
                    }

                    Stepper(value: binding(\.standDurationMinutes), in: 1...30, step: 1) {
                        HStack {
                            Label("Stand duration", systemImage: "figure.stand")
                            Spacer()
                            Text(engine.settings.standDurationFormatted)
                                .foregroundStyle(StandPulsePalette.mint)
                        }
                    }

                    Stepper(value: binding(\.snoozeDurationMinutes), in: 1...15, step: 1) {
                        HStack {
                            Label("Snooze", systemImage: "alarm")
                            Spacer()
                            Text(engine.settings.snoozeDurationFormatted)
                                .foregroundStyle(StandPulsePalette.amber)
                        }
                    }

                    Picker("Max nudges", selection: binding(\.maxSnoozes)) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                        Text("3").tag(3)
                        Text("5").tag(5)
                        Text("Unlimited").tag(0)
                    }
                }

                Section("Alert Style") {
                    Picker("Alert mode", selection: binding(\.alertMode)) {
                        ForEach(AlertMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Button {
                        controller.testAlert()
                    } label: {
                        Label("Test \(engine.settings.alertMode.title) Alert", systemImage: engine.settings.alertMode.symbolName)
                            .foregroundStyle(StandPulsePalette.mint)
                    }
                }

                Section {
                    Toggle("Auto-detect stand up", isOn: binding(\.autoDetectStandUp))
                        .tint(StandPulsePalette.mint)

                    if engine.settings.autoDetectStandUp {
                        Picker("Detection mode", selection: binding(\.detectionSensitivity)) {
                            ForEach(DetectionSensitivity.allCases) { sens in
                                Text(sens.title).tag(sens)
                            }
                        }

                        Text(engine.settings.detectionSensitivity.summary)
                            .font(.caption)
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }

                    Toggle("Auto-start next sit timer", isOn: binding(\.autoStartNextSit))
                        .tint(StandPulsePalette.mint)
                } header: {
                    Text("Automation")
                }

                Section("Active Hours") {
                    Toggle("Schedule active window", isOn: binding(\.activeHoursEnabled))
                        .tint(StandPulsePalette.mint)

                    if engine.settings.activeHoursEnabled {
                        Stepper(value: binding(\.activeStartHour), in: 0...23) {
                            Text("Start: \(StandPulseSettings.formatHourMinute(hour: engine.settings.activeStartHour, minute: 0))")
                        }
                        Stepper(value: binding(\.activeEndHour), in: 0...23) {
                            Text("End: \(StandPulseSettings.formatHourMinute(hour: engine.settings.activeEndHour, minute: 0))")
                        }

                        weekdaySelector
                    }
                }

                Section("Goals & Testing") {
                    Stepper(value: binding(\.dailyStandGoal), in: 1...24) {
                        HStack {
                            Text("Daily stand goal")
                            Spacer()
                            Text("\(engine.settings.dailyStandGoal) stands")
                                .foregroundStyle(StandPulsePalette.mint)
                        }
                    }

                    Toggle("Quick-Test seconds mode", isOn: binding(\.quickTestMode))
                        .tint(StandPulsePalette.amber)

                    Button {
                        controller.engine.triggerReminderNow()
                    } label: {
                        Label("Trigger Reminder Now", systemImage: "bell.badge.fill")
                            .foregroundStyle(StandPulsePalette.amber)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(StandPulsePalette.oledBlack.ignoresSafeArea())
            .navigationTitle("Settings")
        }
    }

    private var weekdaySelector: some View {
        let days: [(Int, String)] = [(1, "S"), (2, "M"), (3, "T"), (4, "W"), (5, "T"), (6, "F"), (7, "S")]
        return HStack(spacing: 6) {
            ForEach(days, id: \.0) { weekday, label in
                let isSelected = engine.settings.activeWeekdays.contains(weekday)
                Button {
                    var updated = engine.settings
                    if isSelected && updated.activeWeekdays.count > 1 {
                        updated.activeWeekdays.remove(weekday)
                    } else {
                        updated.activeWeekdays.insert(weekday)
                    }
                    controller.updateSettings(updated)
                } label: {
                    Text(label)
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(isSelected ? StandPulsePalette.mint : StandPulsePalette.buttonSurface)
                        .foregroundStyle(isSelected ? .black : .white)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    private func binding<T>(_ keyPath: WritableKeyPath<StandPulseSettings, T>) -> Binding<T> {
        Binding(
            get: { engine.settings[keyPath: keyPath] },
            set: { newValue in
                var updated = engine.settings
                updated[keyPath: keyPath] = newValue
                controller.updateSettings(updated)
            }
        )
    }
}
