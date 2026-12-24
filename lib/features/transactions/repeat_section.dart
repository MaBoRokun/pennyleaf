import 'package:material_ui/material_ui.dart';

import '../../domain/calendar_date.dart';
import '../../domain/recurrence.dart';
import '../../l10n/l10n.dart';
import '../../ui/pickers.dart';
import '../../ui/recurrence_text.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'editor_state.dart';

enum _End { never, date, count }

class RepeatSection extends StatelessWidget {
  const RepeatSection({
    required this.value,
    required this.start,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  final RepeatInput value;
  final CalendarDate start;
  final ValueChanged<RepeatInput> onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final end = value.until != null
        ? _End.date
        : value.count != null
        ? _End.count
        : _End.never;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          l10n.repeat,
          action: onRemove == null ? null : l10n.remove,
          onAction: onRemove,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: Space.s,
                runSpacing: Space.xs,
                children: [
                  for (final f in Frequency.values)
                    ChoiceChip(
                      label: Text(switch (f) {
                        Frequency.daily => l10n.daily,
                        Frequency.weekly => l10n.weekly,
                        Frequency.monthly => l10n.monthly,
                        Frequency.yearly => l10n.yearly,
                      }),
                      selected: value.frequency == f,
                      onSelected: (_) =>
                          onChanged(value.copyWith(frequency: f)),
                    ),
                ],
              ),
              _Stepper(
                label: scheduleText(l10n, value.schedule(start)),
                value: value.interval,
                max: 99,
                onChanged: (n) => onChanged(value.copyWith(interval: n)),
              ),
              Wrap(
                spacing: Space.s,
                runSpacing: Space.xs,
                children: [
                  ChoiceChip(
                    label: Text(l10n.endNever),
                    selected: end == _End.never,
                    onSelected: (_) => onChanged(
                      value.copyWith(until: () => null, count: () => null),
                    ),
                  ),
                  ChoiceChip(
                    label: Text(
                      value.until == null
                          ? l10n.endOnDate
                          : l10n.endUntil(context.format.date(value.until!)),
                    ),
                    selected: end == _End.date,
                    onSelected: (_) async {
                      final date = await pickDate(
                        context,
                        value.until ?? start.addMonths(12),
                        first: start,
                      );
                      if (date == null) return;
                      onChanged(
                        value.copyWith(until: () => date, count: () => null),
                      );
                    },
                  ),
                  ChoiceChip(
                    label: Text(l10n.endAfterCount),
                    selected: end == _End.count,
                    onSelected: (_) => onChanged(
                      value.copyWith(until: () => null, count: () => 12),
                    ),
                  ),
                ],
              ),
              if (value.count case final count?)
                _Stepper(
                  label: l10n.times(count),
                  value: count,
                  max: 999,
                  onChanged: (n) => onChanged(value.copyWith(count: () => n)),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.ruleAutomatic),
                subtitle: Text(
                  value.automatic
                      ? l10n.ruleAutomaticOn
                      : l10n.ruleAutomaticOff,
                ),
                value: value.automatic,
                onChanged: (v) => onChanged(value.copyWith(automatic: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Semantics(liveRegion: true, child: Text(label))),
      IconButton(
        tooltip: context.l10n.less,
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove),
      ),
      Text('$value', style: const TextStyle(fontFeatures: tabularFigures)),
      IconButton(
        tooltip: context.l10n.more,
        onPressed: value < max ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}
