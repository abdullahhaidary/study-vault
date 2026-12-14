import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

TextStyle librarySerif(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.bold,
  FontStyle? style,
}) => TextStyle(
  fontFamily: 'Study Serif',
  fontFamilyFallback: const ['Noto Naskh Arabic', 'Noto Sans Arabic'],
  fontSize: size,
  fontWeight: weight,
  fontStyle: style,
  color: color,
  height: 1.22,
);

/// A ruled heading for the desktop library pages and sidebars.
class LibraryHeading extends StatelessWidget {
  const LibraryHeading(this.title, {super.key, this.trailing, this.size = 30});

  final String title;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.9,
                    ),
                    child: Text(
                      title,
                      style: librarySerif(size, color: colors.onSurface),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Expanded(child: Divider()),
                ],
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class LibraryPaper extends StatelessWidget {
  const LibraryPaper({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topLeft,
          radius: 1.65,
          colors: [theme.colorScheme.surface, theme.scaffoldBackgroundColor],
        ),
      ),
      child: child,
    );
  }
}

/// Fine, deterministic flecks on the folder covers and illustrated banners.
class PaperGrain extends CustomPainter {
  const PaperGrain(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(24);
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < size.width * size.height / 37; i++) {
      final dot = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      paint
        ..color = color.withValues(alpha: random.nextDouble() * 0.14)
        ..strokeWidth = 0.4 + random.nextDouble() * 0.9;
      canvas.drawLine(dot, dot.translate(random.nextDouble() * 2, -0.5), paint);
    }
  }

  @override
  bool shouldRepaint(PaperGrain oldDelegate) => color != oldDelegate.color;
}

/// Etched illustrations with the same ink color as their banner.
class LibraryIllustration extends StatelessWidget {
  const LibraryIllustration.books({super.key, required this.color})
    : roadmap = false;
  const LibraryIllustration.roadmap({super.key, required this.color})
    : roadmap = true;

  final Color color;
  final bool roadmap;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Etching(color, roadmap: roadmap),
    child: const SizedBox.expand(),
  );
}

class _Etching extends CustomPainter {
  const _Etching(this.color, {required this.roadmap});

  final Color color;
  final bool roadmap;

  @override
  void paint(Canvas canvas, Size size) {
    final width = roadmap ? 310.0 : 245.0;
    final scale = math.min(size.width / width, size.height / 100);
    canvas
      ..save()
      ..translate(
        (size.width - width * scale) / 2,
        (size.height - 100 * scale) / 2,
      )
      ..scale(scale);
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.2;
    if (roadmap) {
      _landscape(canvas, ink);
    } else {
      _books(canvas, ink);
    }
    canvas.restore();
  }

  void _books(Canvas canvas, Paint ink) {
    canvas.drawPath(
      Path()
        ..moveTo(24, 94)
        ..quadraticBezierTo(27, 52, 58, 16),
      ink,
    );
    for (var i = 0; i < 6; i++) {
      final x = 26.0 + i * 5;
      final y = 81.0 - i * 12;
      final direction = i.isEven ? -1 : 1;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(
            x + direction * 12,
            y - 1,
            x + direction * 17,
            y - 15,
          )
          ..quadraticBezierTo(x + direction * 4, y - 13, x, y),
        ink,
      );
    }
    for (var i = 0; i < 3; i++) {
      final x = 64.0 + (i.isEven ? 0 : 8);
      final y = 20.0 + i * 22;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(x + 31, y - 7)
          ..lineTo(x + 100, y - 5)
          ..quadraticBezierTo(x + 109, y + 1, x + 102, y + 15)
          ..lineTo(x + 4, y + 20)
          ..quadraticBezierTo(x - 4, y + 13, x, y)
          ..lineTo(x + 92, y + 1),
        ink,
      );
      for (var rule = 0; rule < 4; rule++) {
        final line = y + 5 + rule * 3;
        canvas.drawLine(Offset(x + 9, line + 3), Offset(x + 92, line), ink);
      }
    }
    final openBook = Path()
      ..moveTo(157, 88)
      ..quadraticBezierTo(131, 74, 99, 85)
      ..lineTo(120, 52)
      ..quadraticBezierTo(146, 48, 164, 62)
      ..quadraticBezierTo(179, 48, 204, 54)
      ..lineTo(234, 85)
      ..quadraticBezierTo(188, 76, 165, 91)
      ..quadraticBezierTo(161, 95, 157, 88)
      ..lineTo(164, 62);
    canvas.drawPath(openBook, Paint()..color = const Color(0xFF133627));
    canvas.drawPath(openBook, ink);
    for (var i = 0; i < 5; i++) {
      final y = 58.0 + i * 5;
      canvas.drawPath(
        Path()
          ..moveTo(120.0 - 2 * i, y)
          ..quadraticBezierTo(139, y - 5, 157.0 - i, y + 5)
          ..moveTo(170.0 - i, y + 5)
          ..quadraticBezierTo(185, y - 4, 203.0 + 4 * i, y),
        ink,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(91, 92)
        ..quadraticBezierTo(130, 83, 161, 97)
        ..quadraticBezierTo(194, 85, 239, 92),
      ink,
    );
  }

  void _landscape(Canvas canvas, Paint ink) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 79)
        ..quadraticBezierTo(39, 73, 84, 53)
        ..quadraticBezierTo(98, 46, 119, 55)
        ..quadraticBezierTo(142, 60, 166, 44)
        ..quadraticBezierTo(191, 29, 211, 36)
        ..quadraticBezierTo(267, 38, 310, 72)
        ..moveTo(44, 100)
        ..cubicTo(91, 77, 155, 81, 133, 67)
        ..cubicTo(110, 53, 176, 51, 216, 41)
        ..moveTo(93, 100)
        ..cubicTo(164, 82, 177, 76, 151, 64)
        ..cubicTo(138, 56, 190, 52, 221, 41),
      ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(201, 35)
        ..lineTo(201, 21)
        ..lineTo(250, 21)
        ..lineTo(250, 39)
        ..moveTo(214, 36)
        ..lineTo(214, 17)
        ..quadraticBezierTo(225, 1, 236, 17)
        ..lineTo(236, 37)
        ..moveTo(222, 36)
        ..lineTo(222, 27)
        ..quadraticBezierTo(225, 22, 229, 27)
        ..lineTo(229, 37)
        ..moveTo(225, 9)
        ..lineTo(225, 3),
      ink,
    );
    for (final (x, y, height) in [
      (61.0, 68.0, 23.0),
      (72.0, 61.0, 31.0),
      (84.0, 56.0, 19.0),
      (186.0, 38.0, 17.0),
      (258.0, 45.0, 25.0),
      (268.0, 49.0, 16.0),
      (283.0, 74.0, 26.0),
      (293.0, 78.0, 19.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x - 5, y - 4, x, y - height)
          ..quadraticBezierTo(x + 5, y - 6, x, y)
          ..lineTo(x, y - height + 6),
        ink,
      );
    }
    final random = math.Random(31);
    for (var i = 0; i < 85; i++) {
      final x = random.nextDouble() * 300;
      final y = 74 + random.nextDouble() * 23 - (x > 176 ? 10 : 0);
      if (x > 44 && x < 177 && y > 79) continue;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 2 + random.nextDouble() * 5, y - 2),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_Etching oldDelegate) =>
      color != oldDelegate.color || roadmap != oldDelegate.roadmap;
}
