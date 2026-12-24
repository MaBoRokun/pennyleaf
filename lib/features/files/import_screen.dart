import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/csv/csv_codec.dart';
import '../../data/csv/csv_import.dart';
import '../../data/repositories/accounts_repository.dart';
import '../../domain/entities.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/failure_text.dart';
import '../../ui/pickers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../lock/lock.dart';
import 'import_controller.dart';

class ImportScreen extends ConsumerWidget {
  const ImportScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final language = Localizations.localeOf(context).languageCode;
    final controller = ref.read(importProvider.notifier);
    final bytes = await ref
        .read(lockProvider.notifier)
        .outside(ref.read(fileGatewayProvider).pick);
    if (bytes != null) await controller.open(bytes, languageCode: language);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(importProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.importCsv)),
      body: switch (state) {
        ImportIdle(busy: true) => Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.loading),
        ),
        ImportIdle(:final failure) => EmptyState(
          icon: Icons.upload_file,
          title: l10n.importTitle,
          message: failure == null
              ? l10n.importText
              : failureText(l10n, failure),
          action: l10n.importChoose,
          onAction: () => _open(context, ref),
        ),
        ImportReview() => _Review(state),
        ImportWriting(:final progress) => Center(
          child: Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(
                  value: progress,
                  semanticsLabel: l10n.importRunning,
                ),
                const SizedBox(height: Space.m),
                Text(l10n.importRunning),
                const SizedBox(height: Space.m),
                OutlinedButton(
                  onPressed: ref.read(importProvider.notifier).cancel,
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        ),
        ImportDone(:final count) => EmptyState(
          icon: Icons.check_circle_outline,
          title: l10n.importDone(count),
          message: l10n.importDoneText,
          action: l10n.done,
          onAction: context.pop,
        ),
      },
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review(this.state);

  final ImportReview state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final controller = ref.read(importProvider.notifier);
    final plan = state.plan;
    final title = Theme.of(context).textTheme.titleMedium;
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(Space.m),
        children: [
          if (state.file.isOwnExport)
            Text(l10n.importOwnFile)
          else
            ..._mapping(context, ref),
          if (state.failure case final failure?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.m),
              child: Text(
                failureText(l10n, failure),
                style: TextStyle(color: Tokens.of(context).danger),
              ),
            ),
          const SizedBox(height: Space.l),
          if (!state.ready)
            Text(
              state.mustChooseDates
                  ? l10n.importNeedsDateOrder
                  : l10n.importNeedsColumns,
            )
          else if (plan == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            Semantics(
              header: true,
              child: Text(l10n.importPreview, style: title),
            ),
            const SizedBox(height: Space.s),
            Text(l10n.importNewEntries(plan.transactions.length)),
            if (plan.newAccounts.isNotEmpty) ...[
              Text(
                l10n.importNewAccounts(
                  plan.newAccounts.map((a) => a.name).join(', '),
                ),
              ),
              Text(l10n.importNewAccountsText),
            ],
            if (plan.newCategories.isNotEmpty)
              Text(
                l10n.importNewCategories(
                  plan.newCategories.map((c) => c.name).join(', '),
                ),
              ),
            if (plan.duplicates.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.importDuplicates(plan.duplicates.length)),
                subtitle: Text(l10n.importDuplicatesText),
                value: state.includeDuplicates,
                onChanged: controller.setIncludeDuplicates,
              ),
            if (plan.problems.isNotEmpty) ...[
              const SizedBox(height: Space.m),
              Text(
                l10n.importProblems(plan.problems.length),
                style: TextStyle(color: Tokens.of(context).warning),
              ),
              for (final p in plan.problems.take(20))
                Text(
                  l10n.importProblemLine(
                    '${p.line}',
                    _problemText(l10n, p.problem),
                  ),
                ),
              if (plan.problems.length > 20)
                Text(l10n.importProblemsMore(plan.problems.length - 20)),
            ],
            const SizedBox(height: Space.m),
            for (final t in plan.transactions.take(5))
              _PreviewRow(t, plan: plan),
            const SizedBox(height: Space.m),
            FilledButton(
              onPressed: state.importCount == 0 ? null : controller.commit,
              child: Text(l10n.importAction(state.importCount)),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _mapping(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final controller = ref.read(importProvider.notifier);
    final mapping = state.mapping;
    final accounts = [
      for (final a
          in ref.watch(accountsProvider).value ?? const <AccountBalance>[])
        if (!a.account.archived) a.account,
    ];
    final first = state.file.rows.first.cells;
    String column(int i) => first[i].trim().isEmpty || !mapping.hasHeader
        ? '${l10n.importColumn('${i + 1}')}: ${first[i]}'
        : first[i];
    return [
      Semantics(
        header: true,
        child: Text(
          l10n.importMapping,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      const SizedBox(height: Space.s),
      PickerField(
        label: l10n.importAccount,
        value:
            accounts.where((a) => a.id == state.accountId).firstOrNull?.name ??
            l10n.chooseAccount,
        onTap: () async {
          final id = await pickAccount(
            context,
            accounts,
            title: l10n.importAccount,
          );
          if (id != null) {
            await controller.change((s) => s.copyWith(accountId: id));
          }
        },
      ),
      const SizedBox(height: Space.s),
      for (final field in CsvField.values)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s),
          child: DropdownMenu<int?>(
            key: ValueKey((field, state.file)),
            expandedInsets: EdgeInsets.zero,
            label: Text(_fieldText(l10n, field)),
            initialSelection: mapping.columns[field],
            onSelected: (i) => controller.change(
              (s) => s.copyWith(
                mapping: s.mapping.copyWith(
                  columns: {
                    for (final e in s.mapping.columns.entries)
                      if (e.key != field) e.key: e.value,
                    field: ?i,
                  },
                ),
              ),
            ),
            dropdownMenuEntries: [
              DropdownMenuEntry(value: null, label: l10n.importNoColumn),
              for (var i = 0; i < first.length; i++)
                DropdownMenuEntry(value: i, label: column(i)),
            ],
          ),
        ),
      Text(l10n.importDateOrder),
      Wrap(
        spacing: Space.s,
        children: [
          for (final (order, label) in [
            (DateOrder.yearMonthDay, l10n.dateOrderYmd),
            (DateOrder.dayMonthYear, l10n.dateOrderDmy),
            (DateOrder.monthDayYear, l10n.dateOrderMdy),
          ])
            ChoiceChip(
              label: Text(label),
              selected: !state.mustChooseDates && mapping.dateOrder == order,
              onSelected: (_) => controller.change(
                (s) => s.copyWith(
                  dateOrderConfirmed: true,
                  mapping: s.mapping.copyWith(dateOrder: order),
                ),
              ),
            ),
        ],
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.importHeader),
        value: mapping.hasHeader,
        onChanged: (v) => controller.change(
          (s) => s.copyWith(mapping: s.mapping.copyWith(hasHeader: v)),
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.importDecimalComma),
        subtitle: const Text('1 234,50'),
        value: mapping.decimalComma,
        onChanged: (v) => controller.change(
          (s) => s.copyWith(mapping: s.mapping.copyWith(decimalComma: v)),
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.importPositiveSpending),
        value: mapping.positiveIsSpending,
        onChanged: (v) => controller.change(
          (s) => s.copyWith(mapping: s.mapping.copyWith(positiveIsSpending: v)),
        ),
      ),
      DropdownMenu<CsvEncoding?>(
        expandedInsets: EdgeInsets.zero,
        label: Text(l10n.importEncoding),
        initialSelection: state.encoding,
        onSelected: controller.setEncoding,
        dropdownMenuEntries: [
          DropdownMenuEntry(value: null, label: l10n.importEncodingAuto),
          for (final (encoding, label) in [
            (CsvEncoding.utf8, 'UTF-8'),
            (CsvEncoding.utf16le, 'UTF-16 LE'),
            (CsvEncoding.utf16be, 'UTF-16 BE'),
            (CsvEncoding.windows1251, 'Windows-1251'),
            (CsvEncoding.windows1252, 'Windows-1252'),
          ])
            DropdownMenuEntry(value: encoding, label: label),
        ],
      ),
    ];
  }

  static String _fieldText(AppLocalizations l10n, CsvField field) =>
      switch (field) {
        CsvField.date => l10n.date,
        CsvField.amount => l10n.amount,
        CsvField.payee => l10n.payee,
        CsvField.note => l10n.note,
        CsvField.category => l10n.category,
        CsvField.account => l10n.account,
        CsvField.currency => l10n.currency,
        CsvField.tags => l10n.tags,
      };

  static String _problemText(AppLocalizations l10n, CsvProblem problem) =>
      switch (problem) {
        CsvProblem.badDate => l10n.csvBadDate,
        CsvProblem.badAmount => l10n.csvBadAmount,
        CsvProblem.zeroAmount => l10n.csvZeroAmount,
        CsvProblem.badCurrency => l10n.csvBadCurrency,
        CsvProblem.currencyMismatch => l10n.csvCurrencyMismatch,
        CsvProblem.incompleteRow => l10n.csvIncomplete,
        CsvProblem.textTooLong => l10n.csvTextTooLong,
      };
}

class _PreviewRow extends ConsumerWidget {
  const _PreviewRow(this.transaction, {required this.plan});

  final Transaction transaction;
  final CsvPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = {
      for (final a in plan.newAccounts) a.id: a,
      ...?ref.watch(accountNamesProvider).value,
    };
    final categories = {
      for (final c in plan.newCategories) c.id: c,
      ...?ref.watch(categoriesProvider).value,
    };
    final t = transaction;
    final category = categories[t.splits.firstOrNull?.categoryId]?.name ?? '';
    final account = accounts[t.accountId];
    if (account == null) return const SizedBox.shrink();
    return AmountRow(
      title: t.payee.isEmpty ? category : t.payee,
      subtitle: '${context.format.date(t.date)} · $category · ${account.name}',
      trailing: AmountText(Money(t.minor, account.currency), signed: true),
    );
  }
}
