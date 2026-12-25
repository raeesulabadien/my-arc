# Google Sign-In & Encrypted Drive Sync — Developer Setup Guide

My Arc uses **OAuth 2.0 Authorization Code + PKCE** in the system browser (no embedded webview, no pasting tokens).
Everything synced to Google Drive is **end-to-end encrypted on-device** with AES-256-GCM before upload, and stored in Google Drive's hidden **`appDataFolder`** (`drive.appdata` scope) so:
- My Arc can **never** see any of the user's normal Drive files.
- The encrypted sync file does **not** clutter the user's Drive.
- Even Google cannot read tasks, calendar events, habits, prayers, or journal entries.

You do this setup **once**. Your friends and other users never touch Google Cloud — they just tap **Sign in with Google** in the app.

---

## Quick Reference: Where Everything Lives

| What | Where to store it | Commit to Git? | Back up safely? |
|---|---|---|---|
| `google_oauth.json` | Project root (`my_arc/google_oauth.json`) | **NO** (git-ignored) | Yes (password manager) |
| `release.jks` (Android signing key) | `my_arc/android/app/release.jks` (for local release builds) | **NO** (git-ignored) | **CRITICAL** — losing it means users cannot install app updates |
| `key.properties` | `my_arc/android/key.properties` | **NO** (git-ignored) | Keep passwords in password manager |
| `googleAndroidClientId=...` | `C:\Users\<You>\.gradle\gradle.properties` (Windows) or `~/.gradle/gradle.properties` (Linux/macOS) | Outside repo | Yes |
| GitHub Actions Secrets | GitHub repo → **Settings → Secrets and variables → Actions** | Stored encrypted by GitHub | Already in your password manager |

---

## Step 1: Create Your Android Release Keystore (Do This First!)

Doing this **before** creating the Android OAuth client ensures your APK's SHA-1 matches the release key you share with friends.

Open PowerShell in `d:\Personal Projects\my_arc` and run:
```powershell
keytool -genkey -v -keystore android\app\release.jks -alias myarc -keyalg RSA -keysize 2048 -validity 10000
```
- Choose a strong password and **save it in a password manager** (you can use the same password for keystore and key).
- Fill in your name/country when prompted (other fields can be left blank).
- **Immediately back up `android\app\release.jks`** somewhere safe outside this folder (e.g. USB drive or encrypted cloud backup).

Get its **SHA-1 fingerprint** (you will paste this into Google Cloud in Step 4):
```powershell
keytool -list -v -keystore android\app\release.jks -alias myarc | Select-String "SHA1:"
```

*(Optional — if you also want to test debug builds directly from `flutter run` on a USB phone, get your debug SHA-1 too:)*
```powershell
keytool -list -v -keystore $env:USERPROFILE\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android | Select-String "SHA1:"
```

Create `android\key.properties` (git-ignored) for local release APK builds:
```properties
storePassword=YOUR_KEYSTORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=myarc
storeFile=release.jks
```

---

## Step 2: Finish Google Cloud Setup (Free, No Billing Needed)

1. Select your **My-Arc** project at the top of [Google Cloud Console](https://console.cloud.google.com/).
2. **Enable the Google Drive API:**
   - Left menu → **APIs & Services → Library**
   - Search **Google Drive API** → click **Enable**.
3. **Finish Google Auth Platform (Consent Screen):**
   - Left menu → **Google Auth Platform → Overview** (if you haven't finished creation yet: App name `My Arc`, Audience **External**, Contact email yours → **Create**).
4. **Add the exact scopes (Data Access):**
   - Left menu → **Google Auth Platform → Data access** → click **Add or remove scopes**.
   - Tick:
     - `.../auth/userinfo.email`
     - `.../auth/userinfo.profile`
     - `openid`
   - In the filter box, search `drive.appdata` and tick:
     - **`.../auth/drive.appdata`** *(NOT `drive.file`, NOT full `drive`!)*
   - Click **Update** → scroll down and click **Save**.

---

## Step 3: Create Two OAuth Clients

Go to **Google Auth Platform → Clients → Create client**:

### A. Desktop Client (Windows & Linux)
- **Application type:** `Desktop app`
- **Name:** `My Arc Desktop`
- Click **Create**.
- Copy the **Client ID** and **Client secret** into your password manager.

### B. Android Client
- Click **Create client** again.
- **Application type:** `Android`
- **Name:** `My Arc Android`
- **Package name:** `com.myarc.my_arc`
- **SHA-1 certificate fingerprint:** paste the **SHA1** of `release.jks` from Step 1.
- Expand **Advanced settings** → enable **Custom URI scheme**.
- Click **Create** and copy the **Client ID**.
  *(Note: Android clients do NOT have a client secret — that is normal.)*

*(If you also want to test on Android using `flutter run` debug mode, create a second Android client with your debug keystore SHA-1 and use that ID in `google_oauth.json` while developing, and the release client ID in GitHub Secrets.)*

---

## Step 4: Configure Your Local Machine

1. Copy `google_oauth.example.json` to `google_oauth.json` in `d:\Personal Projects\my_arc\` and fill in your values:
   ```json
   {
     "GOOGLE_ANDROID_CLIENT_ID": "YOUR_ANDROID_ID.apps.googleusercontent.com",
     "GOOGLE_DESKTOP_CLIENT_ID": "YOUR_DESKTOP_ID.apps.googleusercontent.com",
     "GOOGLE_DESKTOP_CLIENT_SECRET": "YOUR_DESKTOP_SECRET"
   }
   ```
2. *(No Gradle edits needed — Android automatically reads `GOOGLE_ANDROID_CLIENT_ID` from `google_oauth.json` locally!)*
3. Run and test on Windows:
   ```powershell
   flutter run -d windows --dart-define-from-file=google_oauth.json
   ```
   Open **Settings → Sign in with Google**, approve in the browser, set a **sync passphrase**, and save your **Recovery Key**.

---

## Step 5: Configure GitHub Actions (For Sharing Builds with Friends)

So that every push builds ready-to-use Android, Windows, and Linux apps with Google Sign-In baked in:

1. Convert your `release.jks` to Base64 in PowerShell (copies straight to clipboard):
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("android\app\release.jks")) | Set-Clipboard
   ```
2. In your GitHub repo go to **Settings → Secrets and variables → Actions → New repository secret** and add these **7 secrets**:
   - `GOOGLE_ANDROID_CLIENT_ID` — your Android release Client ID
   - `GOOGLE_DESKTOP_CLIENT_ID` — your Desktop Client ID
   - `GOOGLE_DESKTOP_CLIENT_SECRET` — your Desktop Client Secret
   - `ANDROID_KEYSTORE_BASE64` — paste from clipboard above
   - `ANDROID_KEYSTORE_PASSWORD` — your keystore password
   - `ANDROID_KEY_PASSWORD` — your key password
   - `ANDROID_KEY_ALIAS` — `myarc`

---

## Step 6: Let Your Friend (and Anyone Else) Sign In

- **For quick testing with 1–2 friends:** go to **Google Auth Platform → Audience → Test users → Add users** and add your email + your friend's Gmail. (Note: in Testing mode, Google expires sessions every 7 days.)
- **For everyone (permanent sessions):** go to **Google Auth Platform → Audience → Publish app → Confirm**.
  Because My Arc only uses non-sensitive scopes (`openid`, `email`, `profile`, `drive.appdata`), publishing is free and does not require a paid security audit.

---

## Linux Runtime Note
Token & encryption key storage on Linux uses `libsecret` (`gnome-keyring` on GNOME / Fedora Workstation, or KWallet Secret Service on KDE).

## Security Summary
- **Auth:** OAuth 2.0 Authorization Code + PKCE (S256) + random `state`, loopback redirect bound strictly to `127.0.0.1` on an ephemeral port (3-minute timeout), and granular scope verification on both desktop and Android.
- **Token & Key Storage:** Stored exclusively in the OS keystore (Android Keystore / Windows DPAPI / Linux `libsecret`), never in `SharedPreferences`.
- **Full End-to-End Encryption:** Every record (tasks, calendar, habits, prayers, projects, focus sessions, and encrypted journal) is encrypted locally with AES-256-GCM before upload. The sync key is wrapped with PBKDF2-HMAC-SHA256 (120,000 iterations) + a one-time Recovery Key.
- **Safe Schema Versioning:** Sync envelopes include a `schema` version so older app versions never overwrite newer data formats, and API failures never overwrite remote Drive data.
- **Clean Disconnect:** Revokes the OAuth grant at Google and wipes tokens and local sync keys while leaving local data and Drive backups intact.
