import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/failure.dart';
import '../domain/money.dart';
import '../l10n/l10n.dart';
import 'failure_text.dart';
import 'icons.dart';
import 'theme.dart';

/// Large text needs layouts that stack what is otherwise side by side.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// Whether amounts are hidden below this point in the tree.
class AmountPrivacy extends InheritedWidget {
  const AmountPrivacy({required this.hidden, required super.child, super.key});

  final bool hidden;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmountPrivacy>()?.hidden ??
      false;

  @override
  bool updateShouldNotify(AmountPrivacy oldWidget) =>
      oldWidget.hidden != hidden;
}

/// Formats [amount], or a mask while amounts are hidden. Use it for amounts
/// inside sentences; use [AmountText] for amounts on their own.
String amountLabel(BuildContext context, Money amount, {bool signed = false}) {
  final format = context.format;
  return AmountPrivacy.of(context)
      ? '•••• ${format.symbol(amount.currency)}'
      : format.money(amount, signed: signed);
}

class AmountText extends StatelessWidget {
  const AmountText(
    this.amount, {
    this.style,
    this.color,
    this.signed = false,
    this.shrink = false,
    super.key,
  });

  final Money amount;
  final TextStyle? style;
  final Color? color;
  final bool signed;

  /// Scales a headline amount down to fit instead of cutting digits off.
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      amountLabel(context, amount, signed: signed),
      semanticsLabel: AmountPrivacy.of(context)
          ? context.l10n.amountHidden
          : null,
      maxLines: 1,
      softWrap: false,
      style: (style ?? Theme.of(context).textTheme.titleMedium)!.copyWith(
        color: color,
        fontFeatures: tabularFigures,
      ),
    );
    return shrink
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: text,
          )
        : text;
  }
}

/// Counts from the old value to the new one, so a change is noticed. Uses
/// minor units only for the frames in between; the last frame is exact.
class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount(this.amount, {this.style, super.key});

  final Money amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return AmountText(amount, style: style, shrink: true);
    }
    return TweenAnimationBuilder(
      // A new currency is a new number, not a change of the old one.
      key: ValueKey(amount.currency),
      tween: _MinorTween(end: amount.minor),
      duration: Tokens.of(context).changeDuration,
      curve: Curves.easeOutCubic,
      builder: (context, minor, _) =>
          AmountText(Money(minor, amount.currency), style: style, shrink: true),
    );
  }
}

class _MinorTween extends Tween<int> {
  _MinorTween({super.end});

  @override
  int lerp(double t) => t == 1 ? end! : begin! + ((end! - begin!) * t).round();
}

/// Round icon in the color of a category or an account.
class IconBadge extends StatelessWidget {
  const IconBadge({required this.icon, required this.color, super.key});

  final String icon;
  final int color;

  @override
  Widget build(BuildContext context) {
    final hue = Tokens.of(context).category(color);
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: hue.withValues(alpha: 0.16),
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Icon(
          iconFor(icon),
          size: 20,
          color: Color.lerp(hue, Theme.of(context).colorScheme.onSurface, 0.3),
        ),
      ),
    );
  }
}

/// List row with an amount. The amount moves below the title when large text
/// leaves no room beside it.
class AmountRow extends StatelessWidget {
  const AmountRow({
    required this.title,
    required this.trailing,
    this.leading,
    this.subtitle,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final large = hasLargeText(context);
    final titles = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: large ? 3 : 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyLarge,
        ),
        if (subtitle case final text? when text.isNotEmpty)
          Text(
            text,
            maxLines: large ? 3 : 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: Tokens.of(context).muted,
            ),
          ),
        if (large)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: trailing,
          ),
      ],
    );
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.m,
              vertical: Space.s,
            ),
            child: Row(
              children: [
                if (leading case final icon?) ...[
                  icon,
                  const SizedBox(width: 12),
                ],
                Expanded(child: titles),
                if (!large) ...[const SizedBox(width: 12), trailing],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {this.action, this.onAction, super.key});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, Space.l, Space.s, Space.xs),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        if (action case final label?)
          TextButton(onPressed: onAction, child: Text(label)),
      ],
    ),
  );
}

/// The one raised surface in the app. Never put one inside another.
class Panel extends StatelessWidget {
  const Panel({required this.child, this.padding = Space.m, super.key});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.m),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: const BorderRadius.all(Corner.large),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

/// Progress towards a limit. The tick marks today, so the bar shows pace:
/// a fill left of the tick is slower than planned, right of it is faster.
class PaceMeter extends StatelessWidget {
  const PaceMeter({
    required this.value,
    required this.color,
    this.elapsed,
    super.key,
  });

  final double value;
  final double? elapsed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = Tokens.of(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: value.clamp(0, 1)),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : tokens.changeDuration,
        curve: Curves.easeOutCubic,
        builder: (context, fill, _) => CustomPaint(
          size: const Size(double.infinity, 16),
          painter: _PacePainter(
            fill: fill,
            elapsed: elapsed,
            color: color,
            track: tokens.track,
            tick: Theme.of(context).colorScheme.onSurface,
            rtl: Directionality.of(context) == TextDirection.rtl,
          ),
        ),
      ),
    );
  }
}

class _PacePainter extends CustomPainter {
  const _PacePainter({
    required this.fill,
    required this.elapsed,
    required this.color,
    required this.track,
    required this.tick,
    required this.rtl,
  });

  final double fill;
  final double? elapsed;
  final Color color;
  final Color track;
  final Color tick;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    RRect bar(double width) => RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 4, width, 8),
      const Radius.circular(4),
    );
    canvas.drawRRect(bar(size.width), Paint()..color = track);
    if (fill > 0) {
      canvas.drawRRect(
        bar((size.width * fill).clamp(8, size.width)),
        Paint()..color = color,
      );
    }
    if (elapsed case final part?) {
      final x = (size.width * part.clamp(0, 1)).clamp(1.0, size.width - 1);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = tick
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_PacePainter old) =>
      old.fill != fill ||
      old.elapsed != elapsed ||
      old.color != color ||
      old.track != track;
}

/// One choice out of a few. Segments cannot wrap, so with large text the same
/// choices become chips.
class ChoiceBar<T extends Object> extends StatelessWidget {
  const ChoiceBar({
    required this.choices,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final Map<T, String> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => hasLargeText(context)
      ? SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.xs,
            children: [
              for (final MapEntry(key: value, value: label) in choices.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: value == selected,
                  onSelected: (_) => onSelected(value),
                ),
            ],
          ),
        )
      : SegmentedButton<T>(
          showSelectedIcon: false,
          segments: [
            for (final MapEntry(key: value, value: label) in choices.entries)
              ButtonSegment(value: value, label: Text(label, maxLines: 1)),
          ],
          selected: {selected},
          onSelectionChanged: (s) => onSelected(s.single),
        );
}

/// Explains why there is nothing here and what to do next.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: Space.m),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Space.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: Tokens.of(context).muted,
              ),
            ),
            if (action case final label?) ...[
              const SizedBox(height: Space.m),
              FilledButton(onPressed: onAction, child: Text(label)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Centers content and limits its width on large screens.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    required this.child,
    this.width = Space.contentWidth,
    super.key,
  });

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => SafeArea(
    // Newer Android versions draw apps below the navigation bar.
    top: false,
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    ),
  );
}

/// Steps through months, quarters or years.
class PeriodSwitcher extends StatelessWidget {
  const PeriodSwitcher({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    super.key,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: context.l10n.periodPrevious,
        onPressed: onPrevious,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      IconButton(
        tooltip: context.l10n.periodNext,
        onPressed: onNext,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

/// Shows why [result] failed. Returns whether it worked.
bool succeeded(BuildContext context, Result<Object?> result) {
  if (result case Err(:final failure)) {
    showMessage(context, failureText(context.l10n, failure));
    return false;
  }
  return true;
}

/// Asks before something that cannot be undone. Returns true on agreement.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = true,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final agreed = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: scheme.error)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return agreed ?? false;
}

/// Covers the screen while [work] runs, so that nobody leaves in the middle or
/// starts it twice.
Future<T> showWorking<T>(
  NavigatorState navigator,
  String text,
  Future<T> Function() work,
) async {
  final route = DialogRoute<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: Space.m),
            Expanded(child: Semantics(liveRegion: true, child: Text(text))),
          ],
        ),
      ),
    ),
  );
  unawaited(navigator.push(route));
  try {
    return await work();
  } finally {
    // The work itself may have replaced the navigator.
    if (navigator.mounted && route.isActive) navigator.removeRoute(route);
  }
}

void showMessage(
  BuildContext context,
  String text, {
  String? action,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        // With an action the bar would otherwise stay until it is dismissed.
        persist: false,
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction ?? () {}),
      ),
    );
}
