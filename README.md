# Punchcraft

Punchcraft is an offline-first Flutter app for recording work, calculating earnings, and reviewing payroll periods. After linking a backup code, the app keeps the ledger in local SQLite and uploads changes when the app is open and can reach the backup server.

## Features

- Browse work records by calendar month.
- Add, edit, and delete work entries for a selected date.
- Define work items with configurable conversion rates.
- Convert an item directly to VND or through a chain of other items.
- Enter fractional quantities and conversion rates, such as `215.5` or `1/8`.
- Preserve conversion rules in a daily snapshot so historical entries keep their recorded rates.
- Review earnings by payroll period and by work item.
- Configure the payroll period start day from 1 to 31. Short months use their final day when needed.

## Technology

- Flutter with Dart
- Material UI
- SQLite through `sqflite`
- Feature-first organization with separate data, domain, and presentation layers
- Exact rational arithmetic for quantities and conversions

## Requirements

- Flutter SDK compatible with the Dart SDK constraint `^3.14.0` in `pubspec.yaml`
- Android development environment for running the configured Android app

## Setup

```bash
flutter pub get
flutter run
```

## Backup with a local backend

Run Punchcraft Backend on port `8080` and use a backup code issued by that server. Enter the code at first setup. The **Sao lưu** screen opens from the notice at the bottom of **Tổng kết**.

- Android emulator in debug mode uses `http://10.0.2.2:8080` by default. [Android emulator networking](https://developer.android.com/studio/run/emulator-networking-address)
- With one Android phone attached over USB, use a debug build and forward port `8080` to the computer.

```powershell
adb reverse tcp:8080 tcp:8080
flutter run --dart-define=PUNCHCRAFT_BACKUP_URL=http://127.0.0.1:8080
```

For a deployed API, set `PUNCHCRAFT_BACKUP_URL` to the HTTPS base URL when running or building the app. The app appends the `/v1/backup` route.

## Android error logs

On PowerShell, connect the device over USB and run this for debug or release builds.

```powershell
flutter logs | Select-String -SimpleMatch '[Punchcraft]'
```

Backup API failures include the operation, HTTP status when available, and the app's error code. The logs omit backup codes, request and response bodies, and ledger contents.

## Launcher icon and splash screen

The project configures `punchcraft-icon.png` at the repository root as the Android launcher icon and splash image. After changing this image or its configuration in `pubspec.yaml`, regenerate the native resources:

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

The splash configuration targets Android. iOS and web splash generation are disabled.

## Code quality

```bash
dart format lib
flutter analyze
```

## Project structure

```text
lib/
├── app/          # App initialization and dependency wiring
├── core/         # Shared database setup
├── features/
│   ├── payroll/  # Payroll period and earnings summary
│   ├── tasks/    # Work item definitions and conversions
│   └── work_log/ # Calendar, daily entries, and snapshots
└── shared/       # Formatting and shared widgets
```
