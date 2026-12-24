import '../domain/recurrence.dart';
import '../l10n/l10n.dart';

/// `Every 2 weeks`, in the right plural form.
String scheduleText(AppLocalizations l10n, Schedule s) => switch (s.frequency) {
  Frequency.daily => l10n.everyDays(s.interval),
  Frequency.weekly => l10n.everyWeeks(s.interval),
  Frequency.monthly => l10n.everyMonths(s.interval),
  Frequency.yearly => l10n.everyYears(s.interval),
};
