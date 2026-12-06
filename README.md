# StandPulse — Apple Watch Stand Reminder & Countdown Alarm

**StandPulse** is a standalone watchOS 10+ app (with WidgetKit complications / Smart Stack cards and an iOS 17+ companion app) built to match the OLED mint-and-amber StandPulse UI.

## Core Flow

1. **Sitting Timer** (`45 min` default, configurable `5–120 min`): Counts down to your next stand-up break with a 3-segment mint progress bar and target clock time.
2. **Stand-Up Reminder + Auto-Detect**: At `00:00`, fires your chosen alert (`Vibration`, `Sound`, or `Both`) and activates CoreMotion stand detection (`CMPedometer`, `CMMotionActivityManager`, `CMDeviceMotion`, `CMAltimeter`).
3. **Pre-Standing Snooze / Nag Countdown**: Tap **Snooze** (`5 min` default, configurable `1–15 min`, up to `3` nudges or unlimited) — or allow automatic snooze if ignored — while continuing to listen for stand-up motion.
4. **Standing Countdown Alarm**: Automatically starts as soon as you stand up (with `✓ Auto-detected` badge) or when you tap **Start standing** (`5 min` default, configurable `1–30 min`, extendable with **+2 min** or **Done early**). Plays your completion alarm when finished, logs the session, updates your daily dots & streak, and transitions to the next sitting timer.
5. **Active / Quiet Hours**: Optional schedule (default `9 AM–6 PM`, Mon–Fri) automatically defers reminders outside work/active hours and resumes at the next active window.

---

## Project Structure

- `Shared/` — Platform-agnostic Swift models, state machine (`StandPulseEngine`), `StandDetectionClassifier`, `ActiveHoursSchedule`, `StreakCalculator`, App Group persistence (`SharedStore`), `WatchConnectivityManager`, and SwiftUI visual components (`StandPulseTheme`).
- `StandPulseWatch/` — Standalone watchOS 10+ SwiftUI app (`WKApplication = true`, `WKBackgroundModes = ["alarm"]`), app-scoped `WKExtendedRuntimeSession` alarm manager (`WatchAlertService`), `UNUserNotificationCenter` interactive actions (`WatchNotificationScheduler`), and battery-conscious `CoreMotionStandDetector`.
- `StandPulseWatchWidgets/` — WidgetKit extension providing Smart Stack rectangular cards (`StandPulseCountdownWidget` + `StandPulseProgressWidget`) and watch face complications (`accessoryCircular`, `accessoryRectangular`, `accessoryInline`, `accessoryCorner`).
- `StandPulseiOS/` — Companion iOS 17+ dark-mode app (`Status`, `Settings`, `History` with Swift Charts 7-day bar graph) synced bidirectionally with Apple Watch via `WatchConnectivity`.
- `StandPulseTests/` — `XCTest` suite covering state transitions, wake reconciliation, active/quiet hours, CoreMotion classifier thresholds, and streak calculations.
- `project.yml` — XcodeGen specification (optional; `StandPulse.xcodeproj` is already pre-generated).

---

## Opening & Running in Xcode

1. Open `/home/antigravity/StandPulse/StandPulse.xcodeproj` in **Xcode 15 or Xcode 16+**.
   *(Optional: if you use XcodeGen and modify targets, run `xcodegen generate` in this folder.)*
2. **Signing & App Groups** (for physical devices & shared WidgetKit App Group storage):
   - Select your Apple Developer **Team** under **Signing & Capabilities** for all 4 targets (`StandPulse`, `StandPulseWatchApp`, `StandPulseWatchWidgets`, `StandPulseTests`).
   - Update bundle IDs if needed and ensure the App Group `group.com.standpulse.shared` is registered (note: `SharedStore` gracefully falls back to `UserDefaults.standard` in Simulator if App Groups aren't provisioned).
3. **Run Standalone Watch App**:
   - Choose the **`StandPulseWatchApp`** scheme and select an Apple Watch Simulator (e.g., *Apple Watch Series 10 (46mm)*) or physical watch, then press **⌘R**.
4. **Run Paired iPhone + Watch Companion**:
   - Choose the **`StandPulse`** scheme and select a paired *iPhone + Apple Watch* simulator pair, then press **⌘R**.
5. **Run Unit Tests**:
   - Choose the **`StandPulse`** scheme and press **⌘U** (runs `StandPulseTests`).

---

## Testing Quickly on Simulator or Watch

Hardware motion sensors (`CMPedometer` / `CMDeviceMotion`) do not fire in the iOS/watchOS Simulator. To test the entire flow in seconds:

1. Open **Settings** on the Watch (or iPhone companion) and toggle **Seconds test mode** (`quickTestMode`) ON — intervals switch to fast seconds (`15–45 sec` sit, `10 sec` stand/snooze).
2. Tap **Trigger Reminder Now** to jump directly to `"Time to stand"`.
3. Tap **Simulate Stand Up** (or tap the `"Detecting movement..."` label on Watch while in Seconds test mode) to simulate CoreMotion detecting your rise and immediately launch `"Standing · ✓ Auto-detected"`.

## Alert Mode Note on watchOS

- **In-app / Extended Runtime Session**: `StandPulse` honors `Vibration`, `Sound`, and `Both` directly via `WKExtendedRuntimeSession.notifyUser` / `WKInterfaceDevice.play` and bundled `AVAudioPlayer` chimes (`stand_reminder.wav`, `stand_complete.wav`).
- **System Notifications**: When the watch is asleep and a local notification fires, watchOS respects the Watch's global Silent Mode switch for audible notification chimes while still delivering prominent wrist haptics.
