# HabitArc — Offline-First Habit Tracking System

> **A minimal, offline-first habit tracker built with Flutter and SQLite.**  
> Zero third-party accounts, zero cloud dependencies, rock-solid streak mathematics, and reliable on-device reminders.

---

## Table of Contents
1. [Screenshots](#screenshots)
2. [Setup & Build Steps](#setup--build-steps)
3. [Architecture & Tech Stack Rationale](#architecture--tech-stack-rationale)
4. [Streak Computation & Scheduling Logic](#streak-computation--scheduling-logic)
5. [Notifications, Alarms & Device Restarts](#notifications-alarms--device-restarts)
6. [Date, Timezone & Midnight Boundary Handling](#date-timezone--midnight-boundary-handling)
7. [Automated Testing Suite (26 Tests)](#automated-testing-suite-26-tests)
8. [Bonus Features](#bonus-features)
9. [Assumptions, Limitations & Future Improvements](#assumptions-limitations--future-improvements)
10. [Video Walkthrough Outline (5–10 Min Script)](#video-walkthrough-outline-510-min-script)

---

## Screenshots

| Daily Tab (Habit Cards) | Habits Overview & Cadence | Habit History & Heatmap | Analytics & Offline Backup |
| :---: | :---: | :---: | :---: |
| ![Daily Tab](phone_today.png) | ![Habits Tab](phone_habits.png) | ![Habit Detail](phone_detail.png) | ![Analytics Tab](phone_analytics.png) |

---

## Setup & Build Steps

### Prerequisites
- **Flutter SDK**: `^3.19.0` or higher ([Install Flutter](https://docs.flutter.dev/get-started/install))
- **Android SDK**: API 34+ (tested and verified on Android 16 / API 36)
- **Java**: JDK 17

### 1. Clone the Repository
```bash
git clone https://github.com/pranavdawara-py/HabitArc.git
cd HabitArc
```

### 2. Install Dependencies
```bash
flutter pub get
```

### 3. Run Automated Tests
```bash
flutter test
```
*Expected output: All 26 unit and smoke tests pass.*

### 4. Run on a Connected Device / Emulator
```bash
flutter run
```

### 5. Build Release APK
```bash
flutter build apk --release
```
The output APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`

---

## Architecture & Tech Stack Rationale

### Why Flutter?
- **Cross-Platform Consistency**: A single codebase compiles natively to Android and iOS (as well as desktop and web), ensuring unified business logic and streak calculation across devices.
- **High Performance & Offline Independence**: Compiles directly to ARM64 native machine code with zero external WebView or server runtimes for instant startup and offline execution.
- **Direct Hardware Interop**: Interacts seamlessly with native Android system services like `AlarmManager`, `NotificationManager`, and `BroadcastReceiver` (`BOOT_COMPLETED`).
- **High-Quality, Fluid UI**: Renders at 60–120, responsive safe-area bottom sheets.

### Why Clean Architecture & Decoupled Domain Logic?
The application strictly isolates business logic into three decoupled layers:
```
lib/
├── domain/                  <-- Pure Dart (Zero Flutter/UI dependencies)
│   ├── models/              <-- Habit, HabitLog, StreakResult
│   ├── streak_engine/       <-- Pure StreakEngine algorithm
│   └── habit_utils.dart     <-- Time slots, scheduling eligibility, duration formatters
├── core/
│   ├── database/            <-- SQLite helper, version migrations & DAOs
│   ├── notifications/       <-- flutter_local_notifications & timezone wrappers
│   └── utils/               <-- Date formatting and key normalization
├── data/                    <-- HabitRepository coordinating storage & mutations
└── [Presentation Screens]   <-- Today, Habits, Calendar, HabitDetail, Analytics, HabitForm
```
- **Testability**: The `StreakEngine` is 100% pure Dart. Tests run instantly via `flutter test` without mocking Android activities, databases, or Flutter bindings.
- **Maintainability**: Screen controllers (`ChangeNotifier`) manage UI state independently from persistence and calculation logic.

### Why Provider & ChangeNotifier?
- **Lightweight & Transparent**: Avoids heavy boilerplate or code generation (e.g. Bloc/Riverpod code-gen). State changes flow via `notifyListeners()`, providing high readability and clean lifecycle disposal.

---

## Streak Computation & Scheduling Logic

### 1. Daily Habits (`daily`)
- Computes streaks by walking **backward** from the target date:
  - If today is completed: increments streak.
  - If today is not yet completed: grants a **grace period** (does not break yesterday's streak until the day concludes).
  - If any past scheduled day is missed: the streak immediately terminates (`break`).

### 2. Specific Weekday Habits (`specificDays`)
- Unscheduled days (e.g., weekends for a Mon/Wed/Fri habit) are **skipped without penalty**.
- Example: Completing Friday preserves a streak of 1 through Saturday and Sunday, allowing the user to continue the streak on Monday.

### 3. Periodic Habits (`nPerWeek`, `nPerMonth`, `nPerYear`)
- Aggregates completions within fixed calendar windows (e.g., Monday through Sunday for `nPerWeek`).
- **Live Period Grace**: During an ongoing week, each completion immediately advances the active streak. Rest days mid-week do not break the streak because the qualifying window is still open.
- **Window Evaluation**: Once a past week concludes, if `completedDays < N`, the streak resets to 0. If `completedDays >= N`, the week counts as a fully qualifying period.
- **Prorated First Week**: If a habit is created late in a period (e.g., Saturday for a 3×/week habit), the requirement is dynamically prorated so users are not penalized for days prior to habit creation.

### 4. Retroactive Past-Day Edits
- When a user logs or corrects a past day via the Calendar or History heatmap, `StreakEngine.compute` recalculates the entire history forward and backward, seamlessly repairing or recalculating the streak.

---

## Notifications, Alarms & Device Restarts

### Notification Architecture
- Built on `flutter_local_notifications` paired with the `timezone` package.
- **Exact Alarms**: Uses `AndroidNotificationDetails` with `priority: Priority.high`, `importance: Importance.max`, and channel sound alerts.
- **Two Notification Modes**:
  1. **Gentle Notification**: Dispatches banner notifications for flexible reminders.
  2. **Alarm**: High-priority alert sound for time-sensitive tasks.

### Device Reboot Persistence (`BOOT_COMPLETED`)
In [`android/app/src/main/AndroidManifest.xml`](file:///c:/Users/prana/Downloads/HabitArc/android/app/src/main/AndroidManifest.xml):
```xml
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>

<receiver android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"
          android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED"/>
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
    </intent-filter>
</receiver>
```
When the user reboots their phone, Android triggers `ScheduledNotificationBootReceiver`, which automatically reads the persisted scheduled alarms and reschedules them with `AlarmManager`.

---

## Date, Timezone & Midnight Boundary Handling

1. **Normalized Date Keys**: All log records are indexed by normalized string keys `"YYYY-MM-DD"` (e.g. `2026-10-11`). No time-of-day components are stored in log keys, preventing timestamp drift.
2. **Midnight Separation**: A log entered at `23:59:59` is recorded under `2026-10-10`, and a log entered at `00:00:01` is recorded under `2026-10-11`. Verified by `TEST-17`.
3. **Timezone Awareness**: Schedules translate local device time into `tz.TZDateTime` using `FlutterTimezone.getLocalTimezone()`, preventing DST and timezone skew.
4. **Time Slot Partitioning**:
   - **Morning**: `04:00 – 11:59` (starts early at 4 AM to capture dawn wakeups)
   - **Afternoon**: `12:00 – 16:59`
   - **Evening**: `17:00 – 18:59`
   - **Night**: `19:00 – 03:59` (accommodates night owls without confusing morning)

---

## Automated Testing Suite (26 Tests)

Run all tests with:
```bash
flutter test
```

### Test Scenarios Covered
| ID | Category | Scenario & Verification |
| :--- | :--- | :--- |
| **TEST-01** | Daily | Consecutive daily completions advance streak |
| **TEST-02** | Daily | Missing a scheduled day resets streak to 0 |
| **TEST-03** | Daily | Active today grace period preserves streak |
| **TEST-04** | Daily | Brand new habit starts with 0 streak |
| **TEST-05** | Weekdays | Unscheduled days (Tue/Thu on MWF) skipped without penalty |
| **TEST-06** | Weekdays | Missed scheduled weekday breaks streak |
| **TEST-07** | Weekdays | Weekend gap (Sat/Sun) preserves Friday's streak on Monday |
| **TEST-08** | Countable | Partial progress below target does not count as complete |
| **TEST-09** | Countable | Progress meeting or exceeding target completes habit |
| **TEST-10** | Timed | Exact target time achieved counts as completed |
| **TEST-11** | History | Correcting a past missed day reconnects broken streak |
| **TEST-12** | Statistics | Longest streak is preserved when active streak breaks |
| **TEST-13** | Periodic | `nPerWeek`: 3 completions advance live streak |
| **TEST-14** | Periodic | `nPerWeek`: Incomplete past week resets streak |
| **TEST-15** | Periodic | `nPerWeek`: Two qualifying weeks maintain running streak |
| **TEST-16** | Periodic | `nPerMonth`: 5 completions produce correct monthly streak |
| **TEST-17** | Midnight | Logs at 23:59 and 00:01 attribute to separate dates |
| **TEST-18** | Edge Case | Retroactive logs counted even if habit created after time slot |
| **TEST-19** | Edge Case | Day-1 single completion produces streak of 1 |
| **TEST-20** | Periodic | Mid-week rest days do not break live weekly streak |
| **TEST-21** | Periodic | Prorated first week requirement for weekend creation |
| **TEST-22** | Periodic | Single completion on Day 1 calculates 100% rate |
| **TEST-23** | Multi-Session | `dailyCount` scales `effectiveTarget` (`targetValue × dailyCount`) |
| **TEST-24** | Formatter | `formatDurationSeconds` correctly renders `s`, `m`, `h` |
| **TEST-25** | Timed Seconds | Second-level storage and completion (e.g. 900s = 15m) |
| **TEST-26** | Smoke | App widget tree builds cleanly without error |

---

## Bonus Features

### 1. Offline Data Export & Import (JSON Backup & Restore)
- Users can export their complete database (all habits, logs, and metadata) as an offline JSON string with one tap, or restore an existing backup.
- Located in the **Progress / Analytics** tab via the top-right Backup button.

### 2. Multi-Session Habits (`dailyCount`)
- Users can specify doing a habit multiple times per day (e.g., drink water 8× a day, take medication 2× a day).
- Supported across Yes/No, Countable, and Timed habits with interactive stepper cards.

### 3. 3-Box Timed Targets (Hours, Minutes, Seconds)
- Full second-level precision with separate inputs for Hours, Minutes, and Seconds.
- Integrated stopwatch for live timing.

### 4. Interactive Calendar & Past-Day Quick Jump
- Tap the date header to instantly jump anywhere in the past or future via `DatePicker`.
- Future dates feature a scheduled habit preview and a prominent **"Back to Today"** button.

---

## Assumptions, Limitations & Future Improvements

### Current Assumptions
1. **Local Single-User Device**: All records are tied to the local SQLite database. No account is required.
2. **Device Clock Reliability**: Reminders depend on the user's device system clock.

### Limitations
1. Alarms scheduled beyond 500 simultaneous instances are constrained by Android system limits (the app caps active scheduled alarms safely).
2. Cloud synchronization is not included to preserve the 100% offline-first promise.

### What Would Be Improved With More Time
1. **Interactive Home Screen Widgets**: Android `AppWidgetProvider` glanceable widgets to check off habits directly from the launcher.
2. **Biometric App Lock**: Fingerprint/PIN authentication for private reflection notes.
3. **Custom CSV Export**: Spreadsheet export for deep habit analytics in Excel or Google Sheets.

---

## Video Walkthrough Outline (5–10 Min Script)

| Time | Topic | Demonstration Steps |
| :--- | :--- | :--- |
| **00:00 – 01:30** | **Tech Stack & Architecture** | Explain Flutter + SQLite + Clean Architecture. Highlight how pure Dart `StreakEngine` has zero Flutter dependencies. |
| **01:30 – 03:30** | **Live App Demo: Creation & Logging** | Create a Yes/No habit, a Countable habit (pages), and a Timed habit (HH:MM:SS). Log today's progress with multi-session stepper. |
| **03:30 – 05:00** | **Reminders & System Boot** | Trigger a reminder notification. Explain `AlarmManager` exact alarms and `BOOT_COMPLETED` reboot resilience. |
| **05:00 – 06:30** | **Past Day Edit & Streaks** | Navigate to History / Calendar heatmap. Edit a past day's log; demonstrate the streak instantly recalculating. |
| **06:30 – 08:00** | **Automated Tests Running** | Run `flutter test` in terminal. Show all 26 unit tests passing. |
| **08:00 – 09:30** | **Bonus Features & Challenges** | Demonstrate JSON Backup & Restore. Discuss midnight boundary and periodic streak challenges and how they were solved. |

---

## License
MIT License. Created for the HabitArc coding challenge.
