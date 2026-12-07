# Welcome 2027 Fireworks (Flutter)

Animated fireworks display with a glowing "WELCOME 2027" title.
Press START COUNTDOWN -> 10 second countdown -> fireworks show + music (fireworks start only after the countdown).
Tap anywhere during the show to launch a rocket. Top-right: mute / restart.

## Run it

This zip contains only the Dart code. Generate the platform folders first:

    cd welcome_2027_fireworks
    flutter create . --project-name welcome_2027_fireworks --platforms=android,ios
    flutter pub get
    flutter run

(In Android Studio: open this folder, then run the `flutter create .` command in the Terminal tab.)

## Music

Music starts when the countdown hits 0 and loops. A built-in tune
(`celebration.mp3`) plays by default. To use your own song, put it at
`assets/audio/can_we_kiss_forever.mp3` and it will be used instead.

## Files

- `pubspec.yaml`  – project config (uses the `audioplayers` package)
- `assets/audio/` – put your mp3 here
- `lib/main.dart` – fireworks engine, painter, and title screen
- `test/widget_test.dart` – small smoke test
