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

Before Google sign-in works, enable **Google** in Supabase Dashboard → Authentication → Sign In / Providers and configure your Google **Web application** OAuth Client ID and Client Secret there. Those credentials stay on Supabase and are never included in MR. Note.

In Google Cloud, the Web OAuth client's only Authorized redirect URI should be the Supabase callback URL shown on the Google provider page, normally:

- `https://rmgzkztemzxrmzgiswqz.supabase.co/auth/v1/callback`

Then open Supabase Dashboard → Authentication → URL Configuration → Redirect URLs and add this app callback:

- `mrnote://login-callback` (also allow `mrnote://login-callback/` for compatibility)

MR. Note opens Google sign-in in the system browser and uses Supabase Auth's PKCE flow to return to the app. The app uses the exact callback `mrnote://login-callback` (without a trailing slash) to match Supabase's scheme-and-host deep-link format. Add both the slash and non-slash forms under Additional Redirect URLs if you already configured the earlier trailing-slash version. The Windows installer registers the `mrnote://` protocol; the Android runner registers the same callback in its manifest. Users never enter or store a Google Client Secret in the app.

The app uses only the Supabase publishable key. Never put a Supabase secret/service-role key in the client. Local auto-save works while signed out or offline. When signed in, edits are debounced and uploaded to the user's private backup row; Realtime broadcasts changes to other signed-in devices. Conflicts are merged by note timestamps.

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
