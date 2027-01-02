# The Tiger, Kid, and Elephant

An offline Khmer educational mobile adventure game built with Flutter and
Flame. In Level 1, guide the Kid through Village Trail, solve three Khmer
word-matching gates, avoid the Tiger, and reach the Elephant.

## Requirements

- Flutter 3.50.0 (stable)
- Dart 3.14.0
- Android SDK for Android development
- Ubuntu Linux desktop tools: `clang`, `cmake`, `ninja-build`, `pkg-config`,
  `libgtk-3-dev`, and `libstdc++-12-dev`

The version constraints are also recorded in `pubspec.yaml`. If a newer
compatible Flutter stable release is used, run the validation commands below
before committing dependency changes.

## Install dependencies

From the project root:

```bash
flutter pub get
```

On Ubuntu 24.04, install the Linux desktop build requirements with:

```bash
sudo apt update
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev libstdc++-12-dev
```

## Run on Ubuntu

```bash
flutter run -d linux
```

## Tests and GitHub Actions

Run these checks from the project root without starting a desktop window.

```bash
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --no-pub
flutter test --no-pub test
```

[Flutter CI](https://github.com/Anchhy/The_Tiger-Kid-and_Elephant/actions/workflows/flutter-ci.yml)
runs these checks on pull requests to `main`, pushes to `main`, and manual runs.
After they pass, an Android API 34 emulator runs the offline Level 1 and 2
campaign, audio checks, credits and Level 3–5 navigation tests. CI then builds
a release APK and checks the bundled mazes and asset notices.

## Test on Android

Check the Android toolchain and list available targets:

```bash
flutter doctor -v
flutter emulators
flutter devices
```

This development machine has an emulator named `Medium_Phone_API_37.0`. Start
it and then run the app with:

```bash
flutter emulators --launch Medium_Phone_API_37.0
flutter devices
flutter run -d emulator-5554
```

Use the device ID shown by `flutter devices` if it differs from
`emulator-5554`. A physical Android device can be used after enabling USB
debugging and authorizing the computer.

With the emulator or phone running, run the same integration test locally.

```bash
flutter test --no-pub --dart-define=SUPABASE_URL= -d emulator-5554 integration_test
flutter build apk --release
python3 tool/verify_android_apk.py build/app/outputs/flutter-apk/app-release.apk
```

## Main dependencies

- Flutter SDK for application structure and platform integration
- `material_ui` for Material Design UI on Flutter 3.50+
- Flame `1.38.2` for the game scene

## Project structure

```text
lib/
├── main.dart
├── screens/
│   ├── home_screen.dart
│   ├── level_selection_screen.dart
│   └── game_screen.dart
└── features/
    ├── gameplay/             # Flame movement, input, and level integration
    └── khmer_puzzle/         # Puzzle generation, screens, services, and UI
```

## Play Level 1

1. Choose **ចាប់ផ្ដើមលេង** and **កម្រិតទី១**.
2. Hold a direction button to move. On a keyboard, use the arrow keys or WASD.
3. Step onto each stone gate and match the Khmer words to their meanings. If you
   dismiss the puzzle or use all attempts, step off the marker and return.
4. Avoid the Tiger and reach the Elephant. Replay or Retry starts a fresh
   attempt. Home returns to the title screen.

All five mazes and the Khmer vocabulary work offline. Finish each level to
unlock the next. The Home information button opens the asset credits and
license notices. See the [UI style guide](docs/ui-style-guide.md) and
[Week 8 QA report](docs/week8-qa.md) for the checks and remaining device work.
