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

Then open Supabase Dashboard → Authentication → URL Configuration → Additional Redirect URLs and add both app callback forms:

- `mrnote://login-callback`
- `mrnote://login-callback/`

MR. Note opens Google sign-in in the system browser and uses Supabase Auth's PKCE flow to return to the app. The app uses the exact callback `mrnote://login-callback` (without a trailing slash) to match Supabase's scheme-and-host deep-link format. Keep the Site URL as your normal website URL or its existing fallback; do not use `http://localhost:3000` as the app callback. The Windows installer registers the `mrnote://` protocol; the Android runner registers the same callback in its manifest. Users never enter or store a Google Client Secret in the app.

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

## Reminder and alarm behaviour

- Reminder times are saved to the selected local minute (seconds are cleared) and validated as future times before saving.
- Android requests notification permission and the **Alarms & reminders** special access when an exact alarm is first created. With access granted, alarms use Android's exact alarm-clock schedule mode, including while the device is in low-power idle. If exact-alarm access is declined, MR. Note schedules an inexact fallback and clearly warns that delivery may be late.
- Android alarm notifications use a dedicated high-importance channel with the system notification sound, alarm audio attributes, and vibration. The user can still change or mute this channel, device volume, and Do Not Disturb settings.
- Android's scheduled-notification and boot receivers restore alarms after device restart or app replacement.
- iOS and macOS use local scheduled notifications with sound enabled, subject to the operating system's notification permission and Focus settings.
- Windows and Linux currently check due reminders while MR. Note is running. Windows uses the native alarm toast scenario and looping system alarm tone; Linux requests critical urgency and the desktop theme's alarm sound. Actual sound and presentation depend on the OS notification service and sound settings. Closing the desktop app stops the checks, so desktop delivery while fully closed is not guaranteed.
- Daily and weekly repetitions use the selected local wall-clock time. Time-zone and daylight-saving changes are handled by local-time scheduling; delivery can still be affected by OS permissions and power-management policies.
