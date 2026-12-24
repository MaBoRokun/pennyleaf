import '../domain/recurrence.dart';
import '../l10n/l10n.dart';

/// `Monthly` or `Every 2 months`, in the right plural form.
///
/// An interval of one has its own words: in Ukrainian the plural form "one"
/// also covers 21 and 31, so it cannot say "every month".
String scheduleText(AppLocalizations l10n, Schedule s) =>
    switch ((s.frequency, s.interval)) {
      (Frequency.daily, 1) => l10n.daily,
      (Frequency.weekly, 1) => l10n.weekly,
      (Frequency.monthly, 1) => l10n.monthly,
      (Frequency.yearly, 1) => l10n.yearly,
      (Frequency.daily, final n) => l10n.everyDays(n),
      (Frequency.weekly, final n) => l10n.everyWeeks(n),
      (Frequency.monthly, final n) => l10n.everyMonths(n),
      (Frequency.yearly, final n) => l10n.everyYears(n),
    };
