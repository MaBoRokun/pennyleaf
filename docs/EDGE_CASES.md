# Edge cases

Each row names the test that proves it. Paths are below `test/`.

## Amounts and entry

| Case | Expected | Test |
|---|---|---|
| Comma or point, grouping, `1 234,50 ₴`, non-breaking spaces | Read as the same amount | `domain/amount_input_test.dart` |
| `1,234` | 1234 in English, "too many decimals" in Ukrainian | `domain/amount_input_test.dart` |
| Too many decimals, zero, maximum, division by zero, `2+3×4` | Refused with a reason, or calculated in the right order | `domain/amount_input_test.dart` |
| Text that is no amount | Refused, never read as zero | `domain/amount_input_test.dart`, `widget/lists_test.dart` |
| Pasted amount | Placed in the field | `widget/editor_test.dart` |
| Currency change with entries | Refused with the number of entries | `data/accounts_test.dart`, `widget/lists_test.dart` |
| Changed total of a split entry | Parts are scaled and still add up | `domain/entities_test.dart`, `widget/editor_test.dart` |
| Double tap on Save | One entry | `widget/editor_test.dart`, `data/transactions_test.dart` |
| Transfer to the same account | Refused, also by the database | `widget/editor_test.dart`, `data/transactions_test.dart` |
| Deleting a transfer | Both sides disappear, undo restores both | `data/transactions_test.dart` |
| Total beyond exact integers | The save is refused | `data/transactions_test.dart` |

## Dates, budgets and recurrence

| Case | Expected | Test |
|---|---|---|
| Monthly on the 31st | Last day of short months, then the 31st again | `domain/dates_test.dart` |
| Yearly on 29 February | 28 February, then the 29th in leap years | `domain/dates_test.dart` |
| Daylight saving | Every step is one day | `domain/dates_test.dart` |
| Changed time zone | A stored date has no zone, so it stays | `data/transactions_test.dart` |
| Old and new names of a time zone | Both are known to reminders | `widget/reminders_test.dart` |
| Clock set backwards | Nothing is created or lost; the app locks | `data/planning_test.dart`, `widget/lock_test.dart` |
| End of a year | Periods and occurrences continue | `domain/budget_test.dart`, `domain/dates_test.dart` |
| First day of the week | Calendars follow the language | `ui_format_test.dart` |
| Closed for three months | Missed entries once each, in order | `data/planning_test.dart` |
| Two launches at once | Each entry once | `data/planning_test.dart` |
| Two synced devices | Each entry once; edits and deletions stay | `sync/engine_test.dart` |
| Midnight while the app is open | Today's entries appear | `widget/reminders_test.dart` |
| Editing a rule | Past entries keep their values, none are added | `data/planning_test.dart` |
| Deleting a rule | Asks about entries in the future | `widget/planning_test.dart` |
| Month from the 28th in February | 28 January to 27 February | `domain/budget_test.dart` |
| Limit changed in the middle of a month | Earlier months keep theirs | `domain/budget_test.dart` |
| Rollover over empty months | Adds up | `domain/budget_test.dart` |
| Refunds larger than spending | More is left, no alert | `domain/budget_test.dart` |

## Reports

| Case | Expected | Test |
|---|---|---|
| Empty period, one category | Says so; 100% | `domain/reports_test.dart`, `widget/planning_test.dart` |
| Many small categories | Grouped as "Other" | `domain/reports_test.dart` |
| Negative totals | Shown without a percentage | `domain/reports_test.dart` |
| Missing rate | One report per currency | `domain/reports_test.dart`, `widget/planning_test.dart` |
| Percentages | Add up to 100 | `domain/reports_test.dart` |
| Totals | Equal the entries behind them | `domain/reports_test.dart`, `data/accounts_test.dart` |

## Import, export and backup

| Case | Expected | Test |
|---|---|---|
| Byte order mark, `;`, quoted line breaks, UTF-16, Windows-1251 | Read correctly | `data/csv_test.dart` |
| `03/04/2026` | The app asks | `data/csv_test.dart`, `widget/files_test.dart` |
| 50,000 rows | Imported | `data/csv_test.dart` |
| Bad rows | Listed by line number | `data/csv_test.dart`, `widget/files_test.dart` |
| Cancelled halfway, or one broken record | Nothing is saved | `data/csv_test.dart` |
| Cells starting with `=`, `+`, `-`, `@` | Neutralized, and restored on import | `data/csv_test.dart` |
| Own export imported again | Recognized as duplicates | `data/csv_test.dart` |
| Wrong password, cut file, newer version, no storage | Current data stays | `data/backup_test.dart` |
| Leaving or starting twice while a backup is made or restored | Not possible; progress is shown | `widget/files_test.dart` |
| Restoring a backup after the key was lost | The data is back | `widget/onboarding_test.dart` |
| Backup written by an earlier version | Can be read | `data/backup_test.dart` |

## Platform and life cycle

| Case | Expected | Test |
|---|---|---|
| Killed with unsaved input | The draft comes back | `widget/editor_test.dart` |
| Killed during a write, import, restore or upgrade | State before the write | `data/crash_test.dart` |
| Killed right after changing a setting | The change is stored completely or not at all | `data/preferences_test.dart` |
| A setting cannot be stored | The switch goes back | `widget/lock_test.dart` |
| Return after the chosen delay | Locked | `widget/lock_test.dart` |
| File picker open | No lock loop; locks after five minutes | `widget/lock_test.dart` |
| Biometrics locked out or missing, no device credential | Explained, content stays hidden | `widget/lock_test.dart` |
| Notifications denied or revoked | Explained; nothing stays scheduled | `widget/reminders_test.dart` |
| Permission not asked yet | Asked only when a reminder is turned on | `widget/reminders_test.dart` |
| More than 64 reminders | The nearest 60 days are scheduled | `widget/reminders_test.dart` |
| Rotation, split screen | Input stays | `widget/editor_test.dart` |
| Back button, back gesture, iOS swipe | Ask before losing input; do nothing while locked | `widget/editor_test.dart`, `widget/lock_test.dart` |
| Link while locked | Opens after unlocking | `widget/lock_test.dart` |
| No storage left | Clear message, no partial data | `data/transactions_test.dart`, `data/backup_test.dart` |
| Key lost, file damaged | Recovery screen, files stay | `data/open_database_test.dart`, `widget/onboarding_test.dart` |

## Sync

| Case | Expected | Test |
|---|---|---|
| Lost request, lost answer, repeated and late messages | Same result on all devices | `sync/simulation_test.dart`, `sync/engine_test.dart` |
| Late copy of a refused message | Does not hide the correction | `sync/engine_test.dart` |
| Session ended | Asks to sign in, data stays usable | `widget/sync_test.dart` |
| Another person signs in on the phone | Their account gets none of the open data | `widget/sync_test.dart` |
| A month offline | Sent in batches | `sync/engine_test.dart` |
| Same record edited twice | The later one wins, the other is in the log | `sync/engine_test.dart` |
| Deletion against edit | The deletion wins, the edit is in the log | `sync/engine_test.dart` |
| Sign-out during sync | The run ends safely | `sync/engine_test.dart`, `widget/sync_test.dart` |
| Clock wrong by a year | No effect | `sync/engine_test.dart` |
| Newer data format | "Update the app", data stays usable | `sync/engine_test.dart` |
