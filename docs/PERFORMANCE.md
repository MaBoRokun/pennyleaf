# Performance

Measured with 50,000 entries spread over ten years, in profile mode.

**These are emulator numbers and only indicative.** Android 12 (API 31),
Pixel 4 XL image, 4 cores, 2.5 GB, on a Windows computer that was also busy with
other work. The emulator draws without a graphics card, so the times for drawing
say nothing about a phone. No physical phone was available.

## Results

Three starts each, before and after two optimizations. The middle value is in
bold.

| Measurement | Before | After |
|---|---|---|
| Start until Android reports the first frame | 1834, **2822**, 3538 ms | 1601, **1980**, 2696 ms |
| Start of `main` until entries are visible | 1405, **1723**, 2236 ms | 958, **1542**, 1731 ms |
| Scrolling, building a frame, median | 7.5, **7.6**, 8.0 ms | 4.0, **5.3**, 6.9 ms |
| Scrolling, building a frame, 90th percentile | 19.0, **21.1**, 24.9 ms | 9.7, **11.9**, 21.4 ms |
| Opening the reports | 1111, **1148**, 1316 ms | 521, **543**, 914 ms |
| Switching to a year | 160, **180**, 200 ms | 133, **135**, 168 ms |
| Reading all balances | 8, **10**, 10 ms | 16, **16**, 18 ms |
| Drawing a frame while scrolling, median (no graphics card) | 22.8, **37.3**, 66.2 ms | 15.3, **20.0**, 34.5 ms |

A frame has 16.7 ms on a 60 Hz screen. Building stays below that in most frames;
7 to 30 of about 200 frames took longer.

What changed:

- **Formatters are kept.** Every row used to create its own number and date
  formats. `Formatter` in `lib/ui/format.dart` now exists once per language.
- **The database adds up per day.** The balance chart used to load every entry of
  every account. `AccountsRepository.changes` now loads one row per day.

Reading balances did not get faster. The difference is within what repeated runs
show on this machine.

## Backup

Time from choosing "Save to a file" until the system's save dialog is open, with
455 entries, release build, same emulator:

| Key derivation | Time |
|---|---|
| PBKDF2, 600,000 rounds | 11.6 and 11.7 s |
| Argon2id, 19 MiB, 2 passes | 5.0 s right after the start, then 0.9 and 0.8 s |

In JavaScript, opening a small backup took about 2 s.

## How to repeat it

```sh
flutter build apk --profile -t benchmark/main.dart
adb install -r build/app/outputs/flutter-apk/app-profile.apk
adb shell am start -W -n io.github.maborokun.pennyleaf/.MainActivity   # fills the database
adb shell am force-stop io.github.maborokun.pennyleaf
adb logcat -c
adb shell am start -W -n io.github.maborokun.pennyleaf/.MainActivity   # measures
adb logcat -s flutter:I
```

`benchmark/main.dart` starts the real app, flings the list twelve times and opens
the reports. It replaces the data of an installed Pennyleaf, so use a test device.

## Queries

`test/data/transactions_test.dart` reads the query plans. The entry list, the
balances, the reports and the recurring entries use an index. Text search reads
entries in date order, because it looks inside words.

Importing 50,000 rows from CSV is part of `test/data/csv_test.dart`.
