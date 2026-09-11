# Planning Poker App (Flutter + Dart WebSocket)

This workspace contains:

- Flutter client app for Android, iOS, and Web
- Dart WebSocket server for realtime planning poker sessions

## MVP Features

- Host can create a session and select scoring deck
- Participants can join with a 6-character session code
- Deck options: Fibonacci and T-Shirt sizes
- Votes stay hidden until host reveals
- Only host can reveal, reset, start voting, and end session

## Run the Server

```bash
cd server
dart pub get
dart run bin/server.dart
```

Server defaults to port 8080.

## Run the Flutter App

```bash
flutter pub get
flutter run -d chrome
```

For mobile, use your emulator or physical device target.

## Client Connection URL

- Web: ws://localhost:8080
- iOS simulator: ws://localhost:8080
- Android emulator: ws://10.0.2.2:8080

You can change the server URL in the app entry screen.

## Validate

```bash
flutter analyze
flutter test
cd server && dart analyze
```
