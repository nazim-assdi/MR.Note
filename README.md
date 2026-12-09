# MR. Note

A private, offline-first note-taking web app. The app uses IndexedDB for note storage, with a localStorage fallback, and includes a service worker so the app shell can load offline after its first successful visit.

## Features

- Create, search, pin, edit, organize and trash notes
- Folders and comma-separated tags
- Rich-text editor with headings, emphasis, lists, quotes, code blocks and links
- Automatic local saving and word/character/read-time statistics
- Markdown export, print, and JSON backup/restore
- Dark and light themes, focus mode, responsive mobile layout
- Automatic migration from the previous Executive Desk OS note storage key
- No external fonts, CDN scripts, analytics, sign-in, or cloud sync

## Run locally

Open `index.html` for basic use. For installable/offline PWA support, serve this folder over HTTPS or localhost so the service worker can register.

## Privacy

Notes remain in this browser profile on this device. Clearing browser site data can remove locally stored notes. Use **Backup** regularly to save a portable JSON copy.
