# MR. Note — Flutter notes workspace

MR. Note is an offline-first notes workspace with a low-glare **Sage Night** theme.

## Included
- Notes, folders, tags, favourites, search, trash and restore
- Local auto-save with a visible save state; pending edits are flushed when the app is backgrounded
- Supabase Google Authentication and private per-user cloud backup
- Realtime cross-device backup updates
- Optional Google Drive JSON backup
- One-time, daily and weekly reminders
- Calculator and live local date/time
- Android APK, Windows x64 installer and Linux packages

## Supabase Google login and cloud sync

The app connects to the Supabase project configured in `lib/main.dart`. It stores each user's complete workspace in `public.workspace_backups`, protected by Row Level Security. The primary key is the authenticated user ID, so one account cannot access another user's backup.

Before Google sign-in works, enable **Google** in Supabase Dashboard → Authentication → Sign In / Providers, and enter a Google OAuth Web Client ID and Client Secret. Configure the Google OAuth consent screen and add the Supabase callback URL shown on the Google provider page to the Google Cloud OAuth client's Authorized redirect URIs. The same Web OAuth client ID is used by the app's native Google sign-in flow. Windows/Linux desktop OAuth requires the matching Web OAuth Client Secret and the authorized redirect URI `http://localhost:8000`. MR. Note asks for this once from the profile menu and stores it locally; Android does not need the secret.

The app uses only the Supabase publishable key. Never put a Supabase secret/service-role key in the client. Local auto-save works while signed out or offline. When signed in, edits are debounced and uploaded to the user's private backup row; Realtime broadcasts changes to other signed-in devices. Conflicts are merged by note timestamps.


### OAuth credential notes

Use one Google Cloud **Web application** OAuth client for the Supabase Google provider and the desktop sign-in flow. Add these Authorized redirect URIs to that client:

- `https://rmgzkztemzxrmzgiswqz.supabase.co/auth/v1/callback`
- `http://localhost:8000`

Keep Authorized JavaScript origins empty for this native desktop/mobile app. In Supabase Dashboard, enable Google and save the same Web Client ID and Client Secret. MR. Note already includes the Web Client ID. On Windows/Linux, enter the Web Client Secret once from the profile/account menu; it is stored locally on that device. Android does not need the secret. The desktop OAuth secret is part of a public native-app OAuth flow and is not a service-account key; do not commit it to GitHub.

## Google Drive backup

Configure a Google OAuth client ID in **Settings & sync → Google Drive backup**. Desktop sign-in uses localhost redirect port 8000. Only the `drive.file` scope is requested.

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
