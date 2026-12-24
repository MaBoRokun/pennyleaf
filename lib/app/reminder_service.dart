import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/platform/platform.dart';
import '../data/repositories/planning_repository.dart';
import '../domain/budget.dart';
import '../domain/calendar_date.dart';
import '../domain/entities.dart' as domain;
import '../l10n/l10n.dart';
import 'providers.dart';

/// iOS keeps at most 64 pending notifications and silently drops the rest.
const maxScheduledReminders = 60;

/// Hour of the day for reminders of recurring entries.
const _reminderHour = 9;

/// One reminder per day that has recurring entries, nearest days first.
/// Amounts and names are left out while amounts are hidden.
List<Reminder> planRecurringReminders(
  List<Occurrence> upcoming, {
  required DateTime now,
  required AppLocalizations l10n,
  required bool private,
  required String Function(domain.Transaction template) describe,
}) {
  final days = <CalendarDate, List<Occurrence>>{};
  for (final o in upcoming) {
    (days[o.date] ??= []).add(o);
  }
  final sorted = days.keys.toList()..sort();
  final reminders = <Reminder>[];
  for (final day in sorted) {
    final at = DateTime(day.year, day.month, day.day, _reminderHour);
    if (!at.isAfter(now)) continue;
    if (reminders.length == maxScheduledReminders) break;
    final items = days[day]!;
    reminders.add((
      id: day.year * 10000 + day.month * 100 + day.day,
      at: at,
      title: l10n.remindTitle(items.length),
      body: private
          ? l10n.remindPrivate
          : items.map((o) => describe(o.rule.template)).join(', '),
    ));
  }
  return reminders;
}

/// Alerts that are due now, and the keys to remember so that each threshold
/// notifies once per budget and month.
({List<Reminder> reminders, List<String> sent}) planBudgetAlerts(
  List<BudgetView> budgets, {
  required DateRange period,
  required List<String> sent,
  required AppLocalizations l10n,
  required bool private,
  required String Function(Budget budget) nameOf,
}) {
  String key(BudgetView v, BudgetAlert a) =>
      '${v.budget.id}|${period.start}|${a.name}';
  final reminders = <Reminder>[];
  // Keys of earlier months are no longer needed.
  final kept = {
    for (final k in sent)
      if (k.split('|')[1] == '${period.start}') k,
  };
  for (final view in budgets) {
    final alert = view.status?.alert ?? BudgetAlert.none;
    if (alert == BudgetAlert.none || !kept.add(key(view, alert))) continue;
    // Going straight past 100% must not bring the 80% notice later.
    if (alert == BudgetAlert.over) kept.add(key(view, BudgetAlert.near));
    final name = private ? l10n.remindBudgetPrivate : nameOf(view.budget);
    reminders.add((
      id: 1 + reminders.length,
      at: null,
      title: name,
      body: alert == BudgetAlert.over
          ? l10n.remindBudgetOver
          : l10n.remindBudgetNear,
    ));
  }
  return (reminders: reminders, sent: kept.toList());
}

/// Creates due recurring entries and keeps notifications up to date while the
/// app is open. There is no background service: the system delivers what was
/// scheduled here.
class ReminderService extends ConsumerStatefulWidget {
  const ReminderService({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ReminderService> createState() => _ReminderServiceState();
}

class _ReminderServiceState extends ConsumerState<ReminderService> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(todayProvider),
    );
    ref
      ..listenManual(todayProvider, (_, _) => _createDue())
      ..listenManual(occurrencesProvider, (_, _) {
        // Rules may also arrive through sync or a restored backup.
        _createDue();
        _schedule();
      })
      ..listenManual(preferencesProvider, (before, after) {
        if (before?.recurringReminders != after.recurringReminders ||
            before?.hideAmounts != after.hideAmounts ||
            before?.languageCode != after.languageCode) {
          _schedule();
        }
      });
    WidgetsBinding.instance.addPostFrameCallback((_) => _createDue());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _createDue() => unawaited(ref.read(ledgerProvider).planning.createDue());

  bool get _isDemo => ref.read(isDemoProvider);

  Future<void> _schedule() async {
    if (_isDemo || !mounted) return;
    final preferences = ref.read(preferencesProvider);
    final reminders = ref.read(remindersProvider);
    if (!preferences.recurringReminders || !await reminders.isAllowed()) {
      return reminders.schedule(const []);
    }
    // Waits for the names: a notification must not go out without one.
    final categories = await ref.read(categoriesProvider.future);
    if (!mounted) return;
    final l10n = context.l10n;
    await reminders.schedule(
      planRecurringReminders(
        ref.read(occurrencesProvider).value?.upcoming ?? const [],
        now: ref.read(clockProvider)(),
        l10n: l10n,
        private: preferences.hideAmounts,
        describe: (t) => t.payee.isNotEmpty
            ? t.payee
            : categories[t.splits.firstOrNull?.categoryId]?.name ??
                  l10n.kindTransfer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDemo) {
      ref.listen(budgetsProvider(ref.watch(currentPeriodProvider)), (_, next) {
        if (next.value case final budgets?) unawaited(_alert(budgets));
      });
    }
    return widget.child;
  }

  Future<void> _alert(List<BudgetView> budgets) async {
    final preferences = ref.read(preferencesProvider);
    if (!preferences.budgetReminders) return;
    final categories = await ref.read(categoriesProvider.future);
    if (!mounted) return;
    final l10n = context.l10n;
    final plan = planBudgetAlerts(
      budgets,
      period: ref.read(currentPeriodProvider),
      // Read again after waiting, or two quick changes could both notify.
      sent: ref.read(preferencesProvider).sentAlerts,
      l10n: l10n,
      private: preferences.hideAmounts,
      nameOf: (b) => b.categoryId == null
          ? l10n.budgetOverall
          : categories[b.categoryId]?.name ?? '',
    );
    if (plan.reminders.isEmpty) return;
    // Remembered first, so that a quick second change does not repeat them.
    await ref
        .read(preferencesProvider.notifier)
        .update((p) => p.copyWith(sentAlerts: plan.sent));
    final reminders = ref.read(remindersProvider);
    if (!await reminders.isAllowed()) return;
    for (final r in plan.reminders) {
      await reminders.show(r);
    }
  }
}
