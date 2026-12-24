import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/repositories/planning_repository.dart';
import '../../domain/budget.dart';
import '../../domain/calendar_date.dart';
import '../../domain/money.dart';
import '../../l10n/l10n.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Meter, remaining amount and projection of one budget. State is given in
/// words and by an icon as well as by color.
class BudgetMeter extends ConsumerWidget {
  const BudgetMeter({required this.view, required this.period, super.key});

  final BudgetView view;
  final DateRange period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final tokens = Tokens.of(context);
    final status = view.status!;
    final today = ref.watch(todayProvider);
    Money money(int minor) => Money(minor, view.currency);
    final (color, icon) = switch (status.alert) {
      BudgetAlert.none => (theme.colorScheme.primary, null),
      BudgetAlert.near => (tokens.warning, Icons.warning_amber_rounded),
      BudgetAlert.over => (tokens.danger, Icons.error_outline),
    };
    final over = status.remaining < 0;
    final isCurrent = period.contains(today);
    final projectionOver = status.projected > status.available;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: Space.xs),
                  ],
                  Flexible(
                    child: Text(
                      over
                          ? l10n.budgetOver(
                              amountLabel(context, money(-status.remaining)),
                            )
                          : l10n.budgetLeft(
                              amountLabel(context, money(status.remaining)),
                            ),
                      style: theme.textTheme.titleMedium!.copyWith(
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                l10n.budgetOf(
                  amountLabel(context, money(status.spent)),
                  amountLabel(context, money(status.available)),
                ),
                style: theme.textTheme.bodySmall!.copyWith(
                  color: tokens.muted,
                  fontFeatures: tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          PaceMeter(
            value: status.available <= 0
                ? (status.spent > 0 ? 1 : 0)
                : status.spent / status.available,
            elapsed: isCurrent
                ? (period.start.daysUntil(today) + 1) / period.days
                : null,
            color: color,
          ),
          if (isCurrent && status.spent > 0)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                l10n.budgetPace(amountLabel(context, money(status.projected))),
                style: theme.textTheme.bodySmall!.copyWith(
                  color: projectionOver ? tokens.warning : tokens.muted,
                ),
              ),
            ),
          if (status.carried != 0)
            Text(
              l10n.budgetCarried(
                amountLabel(context, money(status.carried), signed: true),
              ),
              style: theme.textTheme.bodySmall!.copyWith(color: tokens.muted),
            ),
          for (final MapEntry(key: currency, value: minor)
              in view.unconverted.entries)
            Text(
              l10n.budgetUnconverted(
                amountLabel(context, Money(minor, currency)),
              ),
              style: theme.textTheme.bodySmall!.copyWith(color: tokens.warning),
            ),
        ],
      ),
    );
  }
}
