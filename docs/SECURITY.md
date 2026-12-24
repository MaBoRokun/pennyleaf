# Security

## What is protected

| Data | Protection |
|---|---|
| Database on the phone | Encrypted file (SQLite3 Multiple Ciphers, ChaCha20-Poly1305) with a random 256-bit key |
| The key | Android keystore or iOS keychain, through `flutter_secure_storage` |
| Sign-in session | The same secure storage instead of the library's plain preferences |
| Backup file | AES-256-GCM, key from the password with PBKDF2-HMAC-SHA256, 600,000 rounds, random salt |
| Data on the way to the server | HTTPS. A build with an `http` address does not start, except debug builds for a local server |
| Data on the server | Row level security; writes only through one function that takes the user from the session |
| Screen content | App lock, hidden in the app switcher, "hide amounts" |

Details:

- `unlockDatabase` in `lib/data/open_database.dart` refuses to open a database if
  the SQLite library has no encryption. Otherwise the key would be ignored
  silently.
- Android backup and device transfer are off. A copied database would be useless
  without its key. The app's own backup file is the way to move data.
- iOS keeps keychain items when an app is removed. If no database exists, an old
  key is replaced and never reused.
- A lost key or a damaged file leads to a recovery screen. The app never deletes
  the files; a fresh start moves them aside.
- Notifications contain no names while amounts are hidden, and never amounts.
- Release builds log nothing about data, and failures shown to the user contain
  no raw error text.
- CSV cells that a spreadsheet program could run as a formula are neutralized.

## The server

- Tables grant nothing to anonymous visitors and only reading of own rows to
  signed-in users.
- `sync_push` checks types, lengths, currencies, limits, dates and that every
  referenced record belongs to the same user.
- Functions use `set search_path = ''` and full names.
- `delete_account` removes the user and, through foreign keys, all data.
- The app may only contain the publishable key. A secret key is refused at the
  start, and it must never be in this repository.

## What is not protected

- **The app lock** stops a person who holds your unlocked phone. It does not stop
  someone who knows the device PIN, a rooted or infected phone, or forensic
  tools. The key is not tied to the fingerprint.
- **A weak backup password** can be guessed. A forgotten one cannot be recovered
  by anybody.
- **CSV files are plain text.** While a file is shared, a temporary copy lies in
  the app's private cache until the next share or until the system clears it.
- **The server operator** can read synced data.
- **Screenshots** are possible on Android 13 and later. On older versions the
  switch that hides the app in the recent apps list also blocks screenshots.
- **On iOS** the app covers itself when it becomes inactive. This has not been
  checked on a device.
- **The web demo** is not encrypted and holds only sample data. It loads fonts
  from Google's servers.

## Reporting a problem

Open an issue without personal data. For something sensitive, use GitHub's
private vulnerability reporting in the Security tab.
