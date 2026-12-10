# MR. Note — Flutter notes workspace

MR. Note is an offline-first notes workspace with a low-glare **Sage Night** theme.

## Included
- Notes, folders, tags, favourites, search, trash and restore
- Local auto-save with a visible save state; pending edits are flushed when the app is backgrounded
- Optional Firebase Google Authentication and per-user Cloud Firestore backup
- Optional Google Drive JSON backup
- One-time, daily and weekly reminders
- Calculator and live local date/time
- Android APK, Windows x64 installer and Linux packages

## Firebase Google login and cloud auto-save

1. Create a Firebase project.
2. In **Authentication → Sign-in method**, enable **Google**.
3. Create a Cloud Firestore database.
4. Register an Android app and a Windows app in the same Firebase project. Copy each platform's App ID separately.
5. In MR. Note → **Settings & sync → Firebase account & cloud autosave**, enter the Firebase Web API Key, Project ID, Messaging Sender ID, Android App ID and Windows App ID.
6. In **Google Drive backup**, enter the Google OAuth Web Client ID (and the desktop client secret where required). This OAuth client is also used by Firebase Google login.
7. Publish the included `firestore.rules` rules to the project's Firestore database.

MR. Note stores the signed-in user's backup at `users/{uid}/backups/main`. The included rules only allow an authenticated user to read or write their own backup. Local note auto-save remains active when signed out or offline; cloud sync is queued after local persistence.

The Firebase API key and app identifiers are client configuration values, not service-account secrets. Never put a Firebase service-account private key in the app.

**Platform note:** Firebase Authentication and Cloud Firestore for Windows are currently documented as beta. Android is the recommended platform for dependable Firebase cloud sync; the Windows app still retains local auto-save and optional Google Drive backup.

## Google Drive backup

Configure a Google OAuth client ID in **Settings & sync → Google Drive backup**. Desktop sign-in uses the localhost redirect port 8000. Android OAuth setup must match the package name and signing certificate fingerprints. Only the `drive.file` scope is requested for Drive backup.

## Build and test

Install Flutter stable, then run:

```sh
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter build apk --release
flutter build windows --release
flutter build linux --release
```

Windows artifacts include the executable and its runtime DLL/data directory. The installer installs the complete bundle. Linux artifacts are published as a tarball and Debian package. The application is built directly from the source files in `lib/`; no source archive restoration step is used.

## Reminder behaviour

Android schedules local notifications. On Windows and Linux, due reminders are monitored while the app is running; they are not guaranteed to fire after the desktop app has been closed.
