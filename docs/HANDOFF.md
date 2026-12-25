# Handoff

What only the owner can do, in order. Steps 3 to 5 are optional.

## Before you start: what changed on your computer

- Flutter was not installed. Flutter 3.50.4 was downloaded into `.agent/flutter`,
  which Git ignores. Its caches are in `.agent` too. Deleting `.agent` removes all
  of it.
- The first Android build installed two packages into your shared Android SDK
  (`%LOCALAPPDATA%\Android\Sdk`): **NDK 28.2.13676358** and **Android SDK Platform
  35**. The plugins need that NDK. Remove them in Android Studio, SDK Manager, if
  you do not want them.
- Git had no repository here, so one was created. The remote is
  <https://github.com/MaBoRokun/pennyleaf>.

To use the downloaded Flutter in a PowerShell window:

```powershell
$env:PATH = "$PWD\.agent\flutter\bin;$env:PATH"
$env:PUB_CACHE = "$PWD\.agent\pub-cache"
$env:GRADLE_USER_HOME = "$PWD\.agent\gradle"
```

Or install Flutter yourself: <https://docs.flutter.dev/install>.

## 1. Run the app

### Android phone

1. On the phone: Settings, About phone, tap **Build number** seven times. Then in
   Developer options turn on **USB debugging** and connect the phone.
2. Run:

   ```powershell
   flutter run --release
   ```

### iPhone

You need a Mac with Xcode and an Apple ID. CI builds the app for iOS and tests it
on a simulator, but nobody has run it on an iPhone.

1. `open ios/Runner.xcworkspace`
2. Select **Runner** on the left, the target **Runner**, then **Signing &
   Capabilities**. Turn on **Automatically manage signing** and choose your team.
3. On the iPhone: Settings, Privacy & Security, turn on **Developer Mode**.
4. `flutter run --release`, then on the iPhone: Settings, General, VPN & Device
   Management, trust your Apple ID.
5. Check by hand: Face ID lock, the picture in the app switcher, a reminder, and
   saving and opening a backup file.

## 2. Publish the web demo

The code is on GitHub, and CI runs after every push to `main`. The demo is not
published: the workflow **Web demo** is skipped until you turn it on.

1. In the repository: Settings, Pages, **Source**: choose **GitHub Actions**.
2. Settings, Secrets and variables, Actions, **Variables**, **New repository
   variable**: name `PUBLISH_DEMO`, value `true`.
3. The next push to `main` publishes the demo once CI has passed. Without a push:
   Actions, **CI**, open the newest run and choose **Re-run all jobs**.
4. Open `https://maborokun.github.io/pennyleaf/`. If it works, add the address to
   the README.

## 3. Optional: sync

Without this step the app has no sync and does not mention it.

1. Create a free project at <https://supabase.com/dashboard>.
2. Install the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started)
   and run, with the reference from the project's address:

   ```powershell
   supabase login
   supabase link --project-ref YOUR_PROJECT_REF
   supabase db push
   ```

3. In the dashboard: Authentication, URL Configuration. Set **Site URL** and add a
   **Redirect URL**, both `io.github.maborokun.pennyleaf://auth`.
4. Decide about email. The built-in service is for testing: it only delivers to
   members of your Supabase team and sends about 2 emails per hour. Either
   - turn off **Confirm email** under Authentication, Sign In / Providers, Email.
     Password reset then still needs email; or
   - set up your own SMTP server under Authentication, Emails.
5. Build with your address and the **publishable** key from Settings, API Keys:

   ```powershell
   flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
   ```

   Never use the secret key. The app refuses to start with it.

A free project is paused after about a week with little activity. The app keeps
working and syncs again after you resume the project in the dashboard.

To run the server tests on a computer with Docker: `supabase start`, then
`supabase test db`. `supabase status` prints the address and key for
`test/sync_server`.

## 4. Optional: sign releases with your own key

Without it, a version tag publishes a demo APK signed with a debug key. A later
build with your key cannot update that one: people have to uninstall it, which
deletes its data.

1. Create the key and answer the questions:

   ```powershell
   keytool -genkeypair -v -keystore pennyleaf.jks -alias pennyleaf -keyalg RSA -keysize 4096 -validity 10000
   ```

2. Keep `pennyleaf.jks` and its password in a safe place outside this folder. If
   you lose them, you can never update the installed app.
3. Copy the key as text:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\pennyleaf.jks")) | Set-Clipboard
   ```

4. On GitHub: Settings, Secrets and variables, Actions, **New repository secret**.
   Add `ANDROID_KEYSTORE_BASE64` (paste), `ANDROID_KEYSTORE_PASSWORD`,
   `ANDROID_KEY_ALIAS` (`pennyleaf`) and `ANDROID_KEY_PASSWORD`.
5. Publish:

   ```powershell
   git tag v0.1.0
   git push origin v0.1.0
   ```

## 5. Optional: the stores

Nothing here was started. You would need:

- **Google Play**: a developer account, an app bundle
  (`flutter build appbundle`), a privacy policy, the data safety form, and for new
  personal accounts a closed test.
- **Android developer verification**: Google requires verified developers for
  installs on certified devices in the first countries and plans to extend this
  worldwide in 2027. It also affects apps installed outside Google Play, so it
  concerns the APK from GitHub.
- **App Store**: the paid Apple Developer Program, a privacy policy and privacy
  details. Apple also asks about encryption. The app encrypts its database and
  backups with standard algorithms; you have to give that answer.
- With sync, the stores want a way to delete an account. It is in the app under
  Settings, Sync.

## Not finished or not verified

| Platform | State |
|---|---|
| Android | Built, tested and used on emulators only, also as a release build. The system PIN prompt, a reminder for a recurring entry, a budget notification and the system dialogs for saving, sharing and opening files were checked there. No physical phone, no fingerprint sensor, nothing newer than Android 14. |
| iOS | CI makes a release build and passes the integration tests on an iPhone simulator. Never run on an iPhone or used by hand: Face ID, reminders, file dialogs and the picture in the app switcher are **unverified**. |
| Web demo | Built and opened in desktop Chrome from a local server. Not published. |
| Sync server | CI starts Supabase in Docker, runs the database tests and syncs two devices through it. A hosted project, real email and real sign-in links: **unverified**. |
| Workflows | CI runs. **Web demo** waits for step 2. **Release** has never run. |

Also unverified:

- Reminders on phones that end apps to save power. On the Android 12 emulator a
  reminder arrived with the app closed, and the next ones were scheduled again
  after a restart. Android may deliver them up to an hour after 9:00.
- TalkBack and VoiceOver by ear. Labels, targets and contrast are tested.
