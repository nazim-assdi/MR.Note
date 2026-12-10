# MR. Note — Flutter desktop and mobile app

MR. Note is an offline-first note workspace with a low-glare Midnight Aurora theme.

## Included
- Notes, folders, tags, favourites, search, trash and restore
- Local persistence and JSON backup/restore
- Optional Google sign-in and Google Drive backup (drive.file)
- One-time, daily and weekly reminders
- Calculator and live local date/time
- Android, Windows and Linux builds

## Run and test
Install Flutter stable, then run:

```sh
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run
```

## Build
```sh
flutter build apk --release
flutter build windows --release
flutter build linux --release
```

Windows artifacts contain the executable and its runtime DLL/data directory. Linux artifacts are published as a tarball and a Debian package. The application is built from the source files in lib/; no source archive restoration step is used.

## Google Drive OAuth
Configure a Google OAuth client ID in Settings & sync. Desktop sign-in uses the localhost redirect port 8000 and may also require an OAuth client secret. Android OAuth setup must match the package name and signing certificate fingerprints. Only the drive.file scope is requested.

## Reminder behaviour
Android schedules local notifications. On Windows and Linux, due reminders are monitored while the app is running; they are not guaranteed to fire after the desktop app has been closed.
