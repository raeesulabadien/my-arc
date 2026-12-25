# Privacy Policy — My Arc

*Last updated: December 25, 2026*

My Arc is an offline-first personal productivity application. Your data belongs exclusively to you.

## 1. Data Storage & Encryption
- **Local-first:** All tasks, calendar events, habits, prayer logs, focus sessions, and journal entries are stored locally on your device.
- **No developer servers:** My Arc does not operate any backend server, analytics service, or third-party tracking. The developer never receives, views, or stores your personal data.
- **End-to-end encrypted Google Drive sync (optional):** If you choose to sign in with Google, My Arc encrypts your entire snapshot on your device using AES-256-GCM (protected by your sync passphrase and Recovery Key) before uploading it to your own Google Drive's hidden application data folder (`drive.appdata`).

## 2. Google Account Permissions
When you sign in with Google, My Arc requests only the minimum scopes needed:
- `openid`, `email`, `profile` — used solely to display your name, email address, and profile photo inside the app.
- `https://www.googleapis.com/auth/drive.appdata` — used solely to store and sync My Arc's own encrypted backup file inside your Drive's private app data folder. My Arc cannot view, read, or modify any other files in your Google Drive.

Authentication tokens and encryption keys are stored only in your device's secure OS keystore (Android Keystore, Windows DPAPI, or Linux libsecret).

## 3. Revoking Access & Deleting Data
- You can disconnect Google at any time inside **Settings → Disconnect Google**, which revokes My Arc's OAuth token at Google and deletes stored tokens and sync keys from your device.
- You can also revoke access or delete My Arc's hidden app data from your Google Account at [myaccount.google.com/permissions](https://myaccount.google.com/permissions) or in Google Drive under **Settings → Manage apps**.

## 4. Contact
For privacy questions or issues, please open an issue at [github.com/raeesulabadien/my-arc](https://github.com/raeesulabadien/my-arc).
