import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/sync_controller.dart';
import '../../data/platform/platform.dart';
import '../../data/preferences.dart';
import '../../l10n/l10n.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../files/files.dart';
import '../lock/lock.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final demo = ref.watch(isDemoProvider);
    // Samples are written again every day. Restoring or importing real data
    // there would lose it, so both are only offered for the user's own data.
    final ownData =
        demo || ref.watch(sessionProvider).value?.kind != SessionKind.sample;
    final session = ref.watch(sessionProvider).value;
    final preferences = ref.watch(preferencesProvider);
    final ledger = ref.watch(ledgerSettingsProvider).value;
    Future<void> update(Preferences Function(Preferences) change) =>
        ref.read(preferencesProvider.notifier).update(change);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ContentWidth(
        child: ListView(
          children: [
            SectionHeader(l10n.settingsMoney),
            _Link(
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.accounts,
              route: Routes.accounts,
            ),
            _Link(
              icon: Icons.sell_outlined,
              title: l10n.categories,
              route: Routes.categories,
            ),
            _Link(
              icon: Icons.currency_exchange,
              title: l10n.rates,
              route: Routes.rates,
            ),
            if (ledger != null) ...[
              ListTile(
                leading: const Icon(Icons.payments_outlined),
                title: Text(l10n.baseCurrency),
                subtitle: Text(ledger.base.code),
                onTap: () async {
                  final currency = await pickCurrency(context);
                  if (currency != null) {
                    final result = await ref
                        .read(ledgerProvider)
                        .settings
                        .setBase(currency);
                    if (context.mounted) succeeded(context, result);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.event_repeat),
                title: Text(l10n.monthStart),
                subtitle: Text(l10n.monthStartDay('${ledger.monthStartDay}')),
                onTap: () async {
                  final day = await _pickDay(context, ledger.monthStartDay);
                  if (day != null) {
                    final result = await ref
                        .read(ledgerProvider)
                        .settings
                        .setMonthStartDay(day);
                    if (context.mounted) succeeded(context, result);
                  }
                },
              ),
            ],
            SectionHeader(l10n.settingsPrivacy),
            if (!demo) _LockTile(preferences: preferences),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_off_outlined),
              title: Text(l10n.hideAmounts),
              subtitle: Text(l10n.hideAmountsText),
              value: preferences.hideAmounts,
              onChanged: (v) => update((p) => p.copyWith(hideAmounts: v)),
            ),
            if (!demo) ...[
              SectionHeader(l10n.settingsReminders),
              _ReminderTile(
                icon: Icons.autorenew,
                title: l10n.remindRecurring,
                value: preferences.recurringReminders,
                change: (p, v) => p.copyWith(recurringReminders: v),
              ),
              _ReminderTile(
                icon: Icons.speed_outlined,
                title: l10n.remindBudgets,
                value: preferences.budgetReminders,
                change: (p, v) => p.copyWith(budgetReminders: v),
              ),
            ],
            SectionHeader(l10n.settingsData),
            if (ownData)
              _Link(
                icon: Icons.lock_outline,
                title: l10n.backupTitle,
                route: Routes.backup,
              ),
            ListTile(
              leading: const Icon(Icons.table_view_outlined),
              title: Text(l10n.exportCsv),
              subtitle: Text(l10n.exportCsvText),
              onTap: () => exportFile(
                context,
                ref,
                extension: 'csv',
                mimeType: 'text/csv',
                create: ref.read(ledgerProvider).files.exportAllCsv,
              ),
            ),
            if (ownData)
              _Link(
                icon: Icons.upload_file,
                title: l10n.importCsv,
                route: Routes.importCsv,
              ),
            if (ref.watch(accountServiceProvider) != null)
              _Link(icon: Icons.sync, title: l10n.sync, route: Routes.sync),
            SectionHeader(l10n.settingsLook),
            ListTile(
              leading: const Icon(Icons.brightness_6_outlined),
              title: Text(l10n.theme),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Wrap(
                  spacing: Space.s,
                  children: [
                    for (final (choice, label) in [
                      (ThemeChoice.system, l10n.themeSystem),
                      (ThemeChoice.light, l10n.themeLight),
                      (ThemeChoice.dark, l10n.themeDark),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: preferences.theme == choice,
                        onSelected: (_) =>
                            update((p) => p.copyWith(theme: choice)),
                      ),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(l10n.language),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Wrap(
                  spacing: Space.s,
                  children: [
                    // Languages are listed in their own language.
                    for (final (code, label) in [
                      (null, l10n.themeSystem),
                      ('en', 'English'),
                      ('uk', 'Українська'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: preferences.languageCode == code,
                        onSelected: (_) async {
                          await update(
                            (p) => p.copyWith(languageCode: () => code),
                          );
                          if (session?.kind == SessionKind.sample) {
                            ref.read(sessionProvider.notifier).retry();
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
            SectionHeader(l10n.settingsAbout),
            if (!demo && session?.kind != SessionKind.sample)
              ListTile(
                leading: const Icon(Icons.science_outlined),
                title: Text(l10n.welcomeSample),
                subtitle: Text(l10n.sampleSafe),
                onTap: () async {
                  final controller = ref.read(sessionProvider.notifier);
                  context.go(Routes.home);
                  await controller.switchTo(SessionKind.sample);
                },
              ),
            AboutListTile(
              icon: const Icon(Icons.info_outline),
              applicationName: l10n.appName,
              child: Text(l10n.licenses),
            ),
            const SizedBox(height: Space.xl),
          ],
        ),
      ),
    );
  }

  static Future<int?> _pickDay(BuildContext context, int current) =>
      showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(context.l10n.monthStart),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Text(context.l10n.monthStartText),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.m),
              child: Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var day = 1; day <= 28; day++)
                    SizedBox.square(
                      dimension: 48,
                      child: IconButton(
                        isSelected: day == current,
                        style: IconButton.styleFrom(
                          backgroundColor: day == current
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                        onPressed: () => Navigator.pop(context, day),
                        icon: Text('$day'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Link extends StatelessWidget {
  const _Link({required this.icon, required this.title, required this.route});

  final IconData icon;
  final String title;
  final String route;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(route),
  );
}

class _LockTile extends ConsumerWidget {
  const _LockTile({required this.preferences});

  final Preferences preferences;

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    final l10n = context.l10n;
    final lock = ref.read(lockProvider.notifier);
    final outcome = on
        ? await lock.enable(l10n.lockReason)
        : await lock.disable(l10n.lockReason);
    if (!context.mounted) return;
    final problem = switch (outcome) {
      AuthOutcome.success || AuthOutcome.cancelled => null,
      AuthOutcome.lockedOut => l10n.lockLockedOut,
      AuthOutcome.noCredentials => l10n.lockNoCredentials,
      AuthOutcome.unavailable => l10n.lockUnavailable,
    };
    if (problem != null) showMessage(context, problem);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.fingerprint),
          title: Text(l10n.appLock),
          subtitle: Text(l10n.appLockText),
          value: preferences.lockEnabled,
          onChanged: (v) => _toggle(context, ref, v),
        ),
        if (preferences.lockEnabled)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 56, end: Space.m),
            child: Wrap(
              spacing: Space.s,
              children: [
                for (final (seconds, label) in [
                  (0, l10n.lockAtOnce),
                  (60, l10n.lockAfterMinute),
                  (300, l10n.lockAfterFive),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: preferences.lockDelaySeconds == seconds,
                    onSelected: (_) => ref
                        .read(preferencesProvider.notifier)
                        .update((p) => p.copyWith(lockDelaySeconds: seconds)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReminderTile extends ConsumerWidget {
  const _ReminderTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.change,
  });

  final IconData icon;
  final String title;
  final bool value;
  final Preferences Function(Preferences, bool value) change;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    secondary: Icon(icon),
    title: Text(title),
    value: value,
    onChanged: (on) async {
      final l10n = context.l10n;
      // This is the only place that asks for permission.
      final allowed =
          !on || await ref.read(remindersProvider).requestPermission();
      if (allowed) {
        await ref
            .read(preferencesProvider.notifier)
            .update((p) => change(p, on));
      } else if (context.mounted) {
        showMessage(context, l10n.remindersDenied);
      }
    },
  );
}
