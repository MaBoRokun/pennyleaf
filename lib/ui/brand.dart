import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The leaf mark: a leaf whose midrib is also a rising line.
class BrandMark extends StatelessWidget {
  const BrandMark({this.size = 64, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _LeafPainter(
        leaf: Theme.of(context).colorScheme.primary,
        vein: Theme.of(context).colorScheme.surface,
      ),
    ),
  );
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter({required this.leaf, required this.vein});

  final Color leaf;
  final Color vein;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas
      ..drawPath(
        Path()
          ..moveTo(20.5, 3)
          ..cubicTo(10, 3, 4, 8, 4, 15)
          ..cubicTo(4, 19, 7, 21.500, 11, 21.500)
          ..cubicTo(18, 21.500, 21.500, 13, 20.500, 3)
          ..close(),
        Paint()..color = leaf,
      )
      ..drawPath(
        Path()
          ..moveTo(3, 22)
          ..lineTo(9.5, 14.500)
          ..lineTo(12, 16)
          ..lineTo(17, 8),
        Paint()
          ..color = vein
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.leaf != leaf || old.vein != vein;
}

/// Full screen with the mark and optional content below it. Used while the
/// app starts, when it is locked, and before it is set up.
class BrandScreen extends StatelessWidget {
  const BrandScreen({this.children = const [], super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.l),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: BrandMark()),
                if (children.isNotEmpty) const SizedBox(height: Space.l),
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
