<p align="center">
  <img src="assets/images/my_arc_icon.png" alt="My Arc Logo" width="96" height="96" />
</p>

<h1 align="center">My Arc</h1>

<p align="center">
  <strong>Calm, offline-first personal productivity — Tasks, Calendar, Notes, Habits &amp; Deen, Focus, and an End-to-End Encrypted Journal.</strong>
</p>

<p align="center">
  <a href="https://github.com/raeesulabadien/my-arc/releases"><img src="https://img.shields.io/badge/release-v1.0.0-246FE0?style=flat-square" alt="Release v1.0.0" /></a>
  <img src="https://img.shields.io/badge/platforms-Android%20%7C%20Windows%20%7C%20Fedora%20Linux-333333?style=flat-square" alt="Platforms" />
  <img src="https://img.shields.io/badge/encryption-AES--256--GCM-2E7D32?style=flat-square" alt="AES-256-GCM" />
  <a href="https://github.com/raeesulabadien/my-arc/actions/workflows/build_my_arc.yml"><img src="https://github.com/raeesulabadien/my-arc/actions/workflows/build_my_arc.yml/badge.svg" alt="Build Status" /></a>
</p>

---

## Overview

**My Arc** brings your daily tasks, schedule, quick plain-text notes, habits & daily prayer rhythm, focus timer, and private encrypted journal into one fast, distraction-free app across **Android**, **Windows**, and **Fedora Linux**.

Designed with a neutral, low-glare surface palette (warm off-white Light, charcoal Dark, and true-black OLED) and 9 curated accent colors, My Arc works 100% offline first and syncs seamlessly across your own devices using your own Google Drive — encrypted before a single byte leaves your device.

---

## Key Features

- **Today & Inbox Task Management**
  - Clean daily focus view with Today, Overdue, Upcoming, Inbox, and Project workspaces.
  - Fast context-aware Quick Add with natural-language dates, times, priorities (`P1`–`P4`), recurring tasks, subtasks, and local keyword-to-project learning.
  - Tactile haptics, instant completion/undo, and smart recurring occurrence handling.
- **Calendar & Daily Schedule**
  - Month, Week, and Day views with side-by-side agenda on desktop and stacked agenda on mobile.
  - Dimmed past events, completed tasks filtered out of active views, and integrated daily Prayer Schedule.
- **Plain-Text Notes**
  - Fast, Apple Notes / Google Keep-inspired plain-text notes with pinning, archiving, checklists, attachments, and one-tap conversion to tasks.
- **Habits & Deen**
  - 1-tap daily Namaz tracking (`On time`, `Jama'ah`, `Qaza`, `Missed`) with configurable prayer times and reminders.
  - Minimalist 1-tap habit check-ins with streak tracking and a 7-day consistency strip.
- **Focus Timer**
  - 5-Minute Start, Pomodoro (25m), Deep Work (50m), and custom durations with session history and energy tagging.
- **Private Encrypted Journal**
  - Dedicated AES-256-GCM encrypted journal vault with passphrase + Recovery Key unlock.
  - Plaintext lives only in RAM while unlocked, auto-locks when the app is backgrounded/closed, and is strictly excluded from global search.
- **Automatic Encrypted Google Drive Sync**
  - Real-time bidirectional sync (~2s push after edits, lightweight 12s foreground pull) with conflict-free Last-Write-Wins merging and deletion tombstones.
  - Stored in your private Drive `appDataFolder`, encrypted client-side with AES-256-GCM + PBKDF2-HMAC-SHA256.
- **Neutral Themes, OLED & Widgets**
  - `System`, `Light`, `Dark (Charcoal)`, and `Dark (OLED)` modes paired with 9 curated accent colors.
  - Android home-screen widgets (accent-matched) + Desktop Widget Companion Hub (`Ctrl+Shift+M`).

---

## Download & Install (`v1.0.0`)

Grab the latest installers from the **[GitHub Releases](https://github.com/raeesulabadien/my-arc/releases)** page:

| Platform | Package | Install |
| :--- | :--- | :--- |
| **Android** | `My-Arc-Android-arm64-v8a.apk` | Download and install on Android (arm64-v8a for modern phones) |
| **Windows** | `My-Arc-Windows-Setup.exe` | Run the Inno Setup installer (adds Start Menu & optional Desktop shortcut) |
| **Fedora Linux** | `my-arc-1.0.0-1.*.x86_64.rpm` | `sudo dnf install ./my-arc-1.0.0-1.*.x86_64.rpm` |

---

## Security & Privacy

My Arc is built on a **zero-knowledge, offline-first** architecture:

| Layer | Protection |
| :--- | :--- |
| **Cloud Storage** | Uses your own Google Drive hidden `appDataFolder` — no third-party backend servers |
| **Sync Encryption** | Client-side **AES-256-GCM** with **PBKDF2-HMAC-SHA256 (120,000 iterations)** |
| **Private Journal** | Separate AES-256-GCM vault; plaintext only in RAM while unlocked; auto-locks on background/close |
| **OAuth Tokens** | Stored locally in OS secure storage (`flutter_secure_storage`) with PKCE |
| **Privacy Policy** | See [PRIVACY_POLICY.md](PRIVACY_POLICY.md) |

---

## Repository Structure

```text
my_arc/
├── .github/workflows/       # Automated CI builds (Android APK, Windows Installer, Fedora RPM)
├── android/                 # Android native config, home-screen widgets & signing setup
├── assets/images/           # App icon & branding assets
├── lib/
│   ├── models/              # Data models (tasks, events, notes, habits, journal, projects)
│   ├── screens/             # Today, Tasks, Calendar, Notes, Habits, Focus, Journal, Settings
│   ├── services/            # Sync engine, AES-256 vault crypto, Google OAuth, notifications, NLP
│   ├── state/               # AppState controller with optimistic updates & real-time sync
│   ├── theme/               # Neutral surface tokens, OLED mode & 9 accent presets
│   └── widgets/             # Reusable UI components (TaskTile, QuickAddSheet, EventCard, etc.)
├── linux/packaging/         # Fedora RPM packaging script
├── test/                    # Unit, sync, persistence, and responsive E2E widget tests
├── windows/packaging/       # Windows Inno Setup installer script
├── CHANGELOG.md             # Release history
├── GOOGLE_SIGNIN_SETUP.md   # Guide for configuring your own Google OAuth client
└── PRIVACY_POLICY.md        # Privacy policy
```

---

## Building from Source

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel, Dart `>=3.6.0 <4.0.0`)
- Platform toolchain for your target OS (Android SDK / Visual Studio C++ / Linux GTK dev headers)

### Run Tests & Static Analysis
```bash
flutter pub get
dart analyze lib test
flutter test
```

### Build Locally
```bash
# Android (release split APKs)
flutter build apk --release --split-per-abi

# Windows (with optional Desktop Google OAuth client)
flutter build windows --release \
  --dart-define=GOOGLE_DESKTOP_CLIENT_ID=YOUR_CLIENT_ID \
  --dart-define=GOOGLE_DESKTOP_CLIENT_SECRET=YOUR_CLIENT_SECRET

# Linux
flutter build linux --release \
  --dart-define=GOOGLE_DESKTOP_CLIENT_ID=YOUR_CLIENT_ID \
  --dart-define=GOOGLE_DESKTOP_CLIENT_SECRET=YOUR_CLIENT_SECRET
```

For setting up Google Sign-In & Drive Sync in your own fork, see [GOOGLE_SIGNIN_SETUP.md](GOOGLE_SIGNIN_SETUP.md) and [google_oauth.example.json](google_oauth.example.json).
