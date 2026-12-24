import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Three charts drawn with [CustomPainter]. Values arrive as integers in minor
/// units and become floating point only here, as pixel positions.

typedef DonutSlice = ({String label, int value, Color color});

/// Share of a whole. Every slice also needs a labelled row next to the chart:
/// color alone does not identify it.
class DonutChart extends StatelessWidget {
  const DonutChart({
    required this.slices,
    required this.summary,
    required this.child,
    this.onTap,
    super.key,
  });

  final List<DonutSlice> slices;

  /// What a screen reader says instead of the drawing.
  final String summary;

  /// Shown in the hole.
  final Widget child;
  final void Function(int index)? onTap;

  static const _thickness = 26.0;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold(0.0, (sum, s) => sum + s.value);
    final shares = [for (final s in slices) total == 0 ? 0.0 : s.value / total];
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return Semantics(
            container: true,
            label: summary,
            image: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: onTap == null
                  ? null
                  : (details) {
                      final index = _hit(details.localPosition, size, shares);
                      if (index != null) onTap!(index);
                    },
              child: _Morph(
                values: shares,
                builder: (values) => CustomPaint(
                  painter: _DonutPainter(
                    shares: values,
                    colors: [for (final s in slices) s.color],
                    track: Tokens.of(context).track,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(_thickness + 12),
                      child: ExcludeSemantics(child: child),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static int? _hit(Offset position, Size size, List<double> shares) {
    final v = position - size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    // The touch ring is wider than the drawn one.
    if (v.distance > radius + 8 || v.distance < radius - _thickness - 16) {
      return null;
    }
    var angle = math.atan2(v.dy, v.dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    var end = 0.0;
    for (final (i, share) in shares.indexed) {
      end += share * 2 * math.pi;
      if (angle <= end) return i;
    }
    return null;
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.shares,
    required this.colors,
    required this.track,
  });

  final List<double> shares;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const thickness = DonutChart._thickness;
    final radius = size.shortestSide / 2 - thickness / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    final visible = shares.where((s) => s > 0).length;
    if (visible == 0) {
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
      return;
    }
    // Two pixels of background between neighbours, none for a full ring.
    final gap = visible > 1 ? 2 / radius : 0.0;
    var start = -math.pi / 2;
    for (final (i, share) in shares.indexed) {
      final sweep = share * 2 * math.pi;
      if (sweep > 0) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          math.max(sweep - gap, 0.01),
          false,
          paint..color = colors[i % colors.length],
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.shares != shares || old.colors != colors || old.track != track;
}

typedef BarGroup = ({String label, int first, int second, String semantics});

/// Two values side by side for each period.
class PairedBarChart extends StatelessWidget {
  const PairedBarChart({
    required this.groups,
    required this.firstColor,
    required this.secondColor,
    required this.axisLabel,
    this.onTap,
    this.height = 200,
    super.key,
  });

  final List<BarGroup> groups;
  final Color firstColor;
  final Color secondColor;
  final String Function(int minor) axisLabel;
  final void Function(int index)? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final values = [
      for (final g in groups) ...[g.first, g.second],
    ];
    final axis = ValueAxis.around(values);
    return _Morph(
      values: [for (final v in values) axis.fraction(v)],
      builder: (fractions) => _Plot(
        height: height,
        count: groups.length,
        onTap: onTap,
        painter: _BarPainter(
          fractions: fractions,
          groups: groups,
          axis: axis,
          colors: (firstColor, secondColor),
          axisLabel: axisLabel,
          style: _axisStyle(context),
          line: Tokens.of(context).line,
          scaler: MediaQuery.textScalerOf(context),
          onTap: onTap,
        ),
      ),
    );
  }
}

typedef LinePoint = ({String label, int value, String semantics});

/// One value over time.
class LineChart extends StatelessWidget {
  const LineChart({
    required this.points,
    required this.color,
    required this.axisLabel,
    this.onTap,
    this.height = 200,
    super.key,
  });

  final List<LinePoint> points;
  final Color color;
  final String Function(int minor) axisLabel;
  final void Function(int index)? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final axis = ValueAxis.around([for (final p in points) p.value]);
    return _Morph(
      values: [for (final p in points) axis.fraction(p.value)],
      builder: (fractions) => _Plot(
        height: height,
        count: points.length,
        onTap: onTap,
        painter: _LinePainter(
          fractions: fractions,
          points: points,
          axis: axis,
          color: color,
          surface: Theme.of(context).colorScheme.surface,
          axisLabel: axisLabel,
          style: _axisStyle(context),
          line: Tokens.of(context).line,
          scaler: MediaQuery.textScalerOf(context),
          onTap: onTap,
        ),
      ),
    );
  }
}

TextStyle _axisStyle(BuildContext context) => Theme.of(context)
    .textTheme
    .bodySmall!
    .copyWith(color: Tokens.of(context).muted, fontFeatures: tabularFigures);

/// Round axis limits around zero and all values.
final class ValueAxis {
  const ValueAxis._(this.min, this.max, this.step);

  factory ValueAxis.around(List<int> values) {
    final low = values.fold(0, math.min);
    final high = values.fold(0, math.max);
    if (low == 0 && high == 0) return const ValueAxis._(0, 1, 1);
    final rough = math.max((high - low) ~/ 3, 1);
    var power = 1;
    while (power * 10 <= rough) {
      power *= 10;
    }
    final step = [
      1,
      2,
      5,
      10,
    ].map((m) => m * power).firstWhere((s) => s >= rough);
    int floorTo(int v) => (v / step).floor() * step;
    int ceilTo(int v) => (v / step).ceil() * step;
    return ValueAxis._(floorTo(low), ceilTo(high), step);
  }

  final int min;
  final int max;
  final int step;

  /// Position between the bottom (0) and the top (1) of the plot.
  double fraction(int value) => (value - min) / (max - min);

  Iterable<int> get ticks sync* {
    for (var t = min; t <= max; t += step) {
      yield t;
    }
  }
}

class _Plot extends StatelessWidget {
  const _Plot({
    required this.height,
    required this.count,
    required this.painter,
    required this.onTap,
  });

  final double height;
  final int count;
  final _CartesianPainter painter;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = Size(constraints.maxWidth, height);
      return GestureDetector(
        excludeFromSemantics: true,
        onTapUp: onTap == null || count == 0
            ? null
            : (details) => onTap!(painter.indexAt(details.localPosition, size)),
        child: CustomPaint(size: size, painter: painter),
      );
    },
  );
}

/// Shared axis, grid, labels, hit testing and semantics.
abstract class _CartesianPainter extends CustomPainter {
  _CartesianPainter({
    required this.fractions,
    required this.axis,
    required this.axisLabel,
    required this.style,
    required this.line,
    required this.scaler,
    required this.onTap,
  });

  final List<double> fractions;
  final ValueAxis axis;
  final String Function(int minor) axisLabel;
  final TextStyle style;
  final Color line;
  final TextScaler scaler;
  final void Function(int index)? onTap;

  int get count;
  String labelAt(int index);
  String semanticsAt(int index);
  void paintMarks(Canvas canvas, Rect plot);

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    // Beyond this size axis labels would cover the marks. The data table
    // below each chart follows the full text size.
    textScaler: scaler.clamp(maxScaleFactor: 1.4),
    maxLines: 1,
  )..layout();

  late final _tickLabels = [for (final t in axis.ticks) _text(axisLabel(t))];

  Rect plotArea(Size size) {
    final left = _tickLabels.fold(0.0, (w, l) => math.max(w, l.width)) + 8;
    final textHeight = _tickLabels.first.height;
    return Rect.fromLTRB(
      left,
      textHeight / 2,
      size.width,
      size.height - textHeight - 8,
    );
  }

  double slotWidth(Rect plot) => plot.width / math.max(count, 1);

  int indexAt(Offset position, Size size) {
    final plot = plotArea(size);
    return ((position.dx - plot.left) / slotWidth(plot)).floor().clamp(
      0,
      count - 1,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plot = plotArea(size);
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (final (i, tick) in axis.ticks.indexed) {
      final y = plot.bottom - axis.fraction(tick) * plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      final label = _tickLabels[i];
      label.paint(
        canvas,
        Offset(plot.left - 8 - label.width, y - label.height / 2),
      );
    }
    paintMarks(canvas, plot);
    final slot = slotWidth(plot);
    var free = double.negativeInfinity;
    for (var i = 0; i < count; i++) {
      final label = _text(labelAt(i));
      final last = math.max(0.0, size.width - label.width);
      final x = (plot.left + slot * (i + 0.5) - label.width / 2).clamp(
        0.0,
        last,
      );
      // Skip labels that would touch the previous one.
      if (x < free) continue;
      label.paint(canvas, Offset(x, plot.bottom + 8));
      free = x + label.width + 6;
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final plot = plotArea(size);
    final slot = slotWidth(plot);
    return [
      for (var i = 0; i < count; i++)
        CustomPainterSemantics(
          rect: Rect.fromLTWH(plot.left + slot * i, 0, slot, size.height),
          properties: SemanticsProperties(
            label: semanticsAt(i),
            button: onTap != null,
            textDirection: TextDirection.ltr,
            onTap: onTap == null ? null : () => onTap!(i),
          ),
        ),
    ];
  };

  @override
  bool shouldRepaint(_CartesianPainter old) =>
      old.fractions != fractions ||
      old.style != style ||
      old.line != line ||
      old.scaler != scaler;
}

class _BarPainter extends _CartesianPainter {
  _BarPainter({
    required super.fractions,
    required this.groups,
    required super.axis,
    required this.colors,
    required super.axisLabel,
    required super.style,
    required super.line,
    required super.scaler,
    required super.onTap,
  });

  final List<BarGroup> groups;
  final (Color, Color) colors;

  @override
  int get count => groups.length;
  @override
  String labelAt(int index) => groups[index].label;
  @override
  String semanticsAt(int index) => groups[index].semantics;

  @override
  void paintMarks(Canvas canvas, Rect plot) {
    final slot = slotWidth(plot);
    final width = math.min(slot * 0.34, 20.0);
    final zero = plot.bottom - axis.fraction(0) * plot.height;
    for (var i = 0; i < fractions.length; i++) {
      final top = plot.bottom - fractions[i] * plot.height;
      final center = plot.left + slot * (i ~/ 2 + 0.5);
      final left = i.isEven ? center - width - 1 : center + 1;
      final up = top <= zero;
      const radius = Radius.circular(4);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            left,
            math.min(top, zero),
            left + width,
            math.max(top, zero),
          ),
          topLeft: up ? radius : Radius.zero,
          topRight: up ? radius : Radius.zero,
          bottomLeft: up ? Radius.zero : radius,
          bottomRight: up ? Radius.zero : radius,
        ),
        Paint()..color = i.isEven ? colors.$1 : colors.$2,
      );
    }
  }
}

class _LinePainter extends _CartesianPainter {
  _LinePainter({
    required super.fractions,
    required this.points,
    required super.axis,
    required this.color,
    required this.surface,
    required super.axisLabel,
    required super.style,
    required super.line,
    required super.scaler,
    required super.onTap,
  });

  final List<LinePoint> points;
  final Color color;
  final Color surface;

  @override
  int get count => points.length;
  @override
  String labelAt(int index) => points[index].label;
  @override
  String semanticsAt(int index) => points[index].semantics;

  @override
  void paintMarks(Canvas canvas, Rect plot) {
    if (fractions.isEmpty) return;
    final slot = slotWidth(plot);
    final offsets = [
      for (final (i, f) in fractions.indexed)
        Offset(plot.left + slot * (i + 0.5), plot.bottom - f * plot.height),
    ];
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final o in offsets.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    final zero = plot.bottom - axis.fraction(0) * plot.height;
    canvas
      ..drawPath(
        Path.from(path)
          ..lineTo(offsets.last.dx, zero)
          ..lineTo(offsets.first.dx, zero)
          ..close(),
        Paint()..color = color.withValues(alpha: 0.10),
      )
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      )
      // Only the latest value is marked; the axis serves the others.
      ..drawCircle(offsets.last, 6, Paint()..color = surface)
      ..drawCircle(offsets.last, 4, Paint()..color = color);
  }
}

/// Animates a list of positions from the previous data to the new data.
class _Morph extends StatelessWidget {
  const _Morph({required this.values, required this.builder});

  final List<double> values;
  final Widget Function(List<double> values) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: _ListTween(end: values),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Tokens.of(context).changeDuration,
    curve: Curves.easeInOutCubic,
    builder: (context, current, _) => builder(current),
  );
}

class _ListTween extends Tween<List<double>> {
  _ListTween({super.end});

  @override
  List<double> lerp(double t) {
    if (t == 1) return end!;
    return [
      for (final (i, to) in end!.indexed)
        (i < begin!.length ? begin![i] : 0.0) * (1 - t) + to * t,
    ];
  }
}

/// Colored square plus name. Text keeps the text color.
class LegendItem extends StatelessWidget {
  const LegendItem({required this.color, required this.label, super.key});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(3)),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}
