# MR. Note

A private, offline-first note workspace with optional Google account sign-in and automatic backup to a dedicated folder in the user's Google Drive.

## Features

- Create, edit, search, pin, organize, trash and restore notes
- Rich-text editor, folders, tags, Markdown export, print and JSON backup/restore
- Automatic IndexedDB storage with a localStorage fallback
- Google account connection using Google Identity Services (no password handling)
- Debounced automatic Drive backup to `My Drive/MR. Note/MR.Note-Backup.json`
- Merge local and cloud notes by note ID and newest update timestamp when connecting
- Note-linked one-time, daily and weekly reminders; browser notifications when permission is granted
- Safe arithmetic calculator (no `eval`), calculator history, live local time/date
- Dark/light themes, focus mode, responsive layout and installable PWA shell
- Migration from the previous Executive Desk OS notes key

## Google Drive setup (one-time)

1. Open [Google Cloud Console Credentials](https://console.cloud.google.com/apis/credentials) and create or select a project.
2. Configure the Google Auth Platform OAuth consent screen.
3. Enable the Google Drive API.
4. Create an OAuth client with application type **Web application**.
5. Add your site origin to **Authorized JavaScript origins**. For this GitHub Pages project, the origin is `https://nazim-assdi.github.io` (no repository path). Add `http://localhost:...` only when testing from a local server.
6. Copy the OAuth **Client ID** (the value ending in `.apps.googleusercontent.com`) into MR. Note → Tools → Google Drive, save it, then choose **Continue with Google**.

The app requests `openid`, `email`, `profile` and `drive.file`. It does not access Gmail messages or unrelated Drive files. The OAuth Client ID is public; never paste a Client Secret into the app. Access tokens are kept in memory only and are not written to localStorage. Users reconnect Google after a fresh browser session.

## Autosave and offline behavior

Notes are saved locally first. If Google is connected, edits are uploaded to Drive after a short debounce. Offline edits remain in local storage and are queued for sync when connectivity returns and the Google session is still active. After a page reload, reconnect Google to authorize a fresh session and synchronize.

The app shell can open offline after a successful visit over HTTPS/localhost. Google sign-in and Drive synchronization require an internet connection. Browser reminders can trigger while the app/PWA is running; a closed browser cannot guarantee scheduled alarms without a separate push-notification backend.

## Run locally

Open `index.html` for basic local note-taking. Service worker/PWA installation requires HTTPS or localhost.

## Privacy and backup

Local notes remain in this browser profile. The cloud backup is stored in the user's own Google Drive folder created by this app. Clearing browser data can remove local notes and cached Drive file identifiers; a manual JSON backup is still recommended.
