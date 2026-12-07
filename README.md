# The Tiger, Kid, and Elephant

An offline Khmer educational mobile adventure game built with Flutter and
Flame. The Week 2–3 foundation connects app navigation, a Flame movement
preview, and Khmer puzzle checkpoints.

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

To validate the code without starting a desktop window:

```bash
dart format lib test
flutter analyze
flutter test
```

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

## Week 2–3 implementation

- Home navigation opens a five-level selector; Level 1 launches the game and
  Levels 2–5 remain locked pending progress support.
- Level 1 currently uses a Flame movement preview while the maze layout is
  pending.
- Reaching the preview checkpoint opens an easy, three-pair Khmer animal
  word-matching puzzle. The game pauses while it is open and receives a
  completion result when solved or exhausted, or `null` if dismissed early.
- The Khmer puzzle module also supports picture matching and syllable ordering.
- Puzzle loading, attempts, feedback, retry/close behavior, and completion
  events are covered by automated tests.

See [docs/week2-integration.md](docs/week2-integration.md) for the gameplay
integration details and handoff notes.

## Known limitations

- The Level 1 scene is a movement preview, not the finished maze.
- Tiger chase AI, elephant goal gameplay, maze configuration, and full gameplay
  HUD are not integrated yet.
- Levels 2–5 are locked until progress tracking is available.
- No Firebase, backend, or online service is configured; the game targets
  offline use.
- Android runtime verification requires a running emulator or connected device.
- Linux desktop builds require the Ubuntu packages listed above.
