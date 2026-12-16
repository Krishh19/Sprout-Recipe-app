import 'package:flutter/material.dart';

enum KitchenSymbol { home, bowl, scan, cookbook, chef, basket, planner }

/// Drawn on a 28-unit grid with rounded strokes and an optional filled state.
class KitchenIcon extends StatelessWidget {
  const KitchenIcon(
    this.symbol, {
    super.key,
    required this.color,
    this.size = 24,
    this.filled = false,
  });
  final KitchenSymbol symbol;
  final Color color;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: CustomPaint(
      size: Size.square(size),
      painter: _KitchenPainter(symbol, color, filled),
    ),
  );
}

class _KitchenPainter extends CustomPainter {
  const _KitchenPainter(this.symbol, this.color, this.filled);
  final KitchenSymbol symbol;
  final Color color;
  final bool filled;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final ink = Paint()..color = color;
    void line(double x, double y, double a, double b) =>
        canvas.drawLine(Offset(x, y), Offset(a, b), stroke);
    void shape(Path path, {Path? holes}) {
      if (filled) {
        canvas.drawPath(
          holes == null
              ? path
              : Path.combine(PathOperation.difference, path, holes),
          ink,
        );
      }
      canvas.drawPath(path, stroke);
    }

    switch (symbol) {
      case KitchenSymbol.home:
        line(2, 13, 14, 3);
        line(14, 3, 26, 13);
        final door = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(11, 14, 6, 12),
              const Radius.circular(3),
            ),
          );
        shape(
          Path()
            ..moveTo(5, 11)
            ..lineTo(14, 3.5)
            ..lineTo(23, 11)
            ..lineTo(23, 22)
            ..quadraticBezierTo(23, 25, 20, 25)
            ..lineTo(8, 25)
            ..quadraticBezierTo(5, 25, 5, 22)
            ..close(),
          holes: door,
        );
        if (!filled) {
          canvas.drawPath(
            Path()
              ..moveTo(11, 25)
              ..lineTo(11, 18)
              ..cubicTo(11, 14, 17, 14, 17, 18)
              ..lineTo(17, 25),
            stroke,
          );
        }
        line(21, 8, 21, 4);
      case KitchenSymbol.bowl:
        line(16, 13, 22, 2.5);
        line(19, 13, 26, 5);
        for (final x in [6.0, 11.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 9)
              ..cubicTo(x + 3, 7, x - 2, 6, x + 1, 3),
            stroke,
          );
        }
        shape(
          Path()
            ..moveTo(2, 13)
            ..lineTo(26, 13)
            ..cubicTo(23, 27, 5, 27, 2, 13)
            ..close(),
        );
        line(10, 25, 18, 25);
      case KitchenSymbol.scan:
        for (var i = 0; i < 4; i++) {
          canvas.save();
          canvas.translate(14, 14);
          canvas.rotate(i * 1.5707963268);
          canvas.drawPath(
            Path()
              ..moveTo(-11, -6)
              ..lineTo(-11, -8)
              ..quadraticBezierTo(-11, -11, -8, -11)
              ..lineTo(-6, -11),
            stroke,
          );
          canvas.restore();
        }
        shape(
          Path()
            ..moveTo(14, 12)
            ..cubicTo(3, 7, 9, 24, 14, 20)
            ..cubicTo(19, 24, 25, 7, 14, 12)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(14, 9)
            ..quadraticBezierTo(14, 5, 19, 6)
            ..quadraticBezierTo(18, 10, 14, 9),
          ink,
        );
      case KitchenSymbol.cookbook:
        final ribbon = Path()
          ..moveTo(13, 3)
          ..lineTo(19, 3)
          ..lineTo(19, 14)
          ..lineTo(16, 12)
          ..lineTo(13, 14)
          ..close();
        shape(
          Path()
            ..moveTo(5, 22)
            ..lineTo(5, 7)
            ..quadraticBezierTo(5, 3, 9, 3)
            ..lineTo(23, 3)
            ..lineTo(23, 19)
            ..lineTo(9, 19)
            ..quadraticBezierTo(5, 19, 5, 22)
            ..close(),
          holes: ribbon,
        );
        if (!filled) canvas.drawPath(ribbon, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(5, 22)
            ..quadraticBezierTo(5, 25, 9, 25)
            ..lineTo(23, 25),
          stroke,
        );
        line(21, 20, 21, 24);
      case KitchenSymbol.chef:
        shape(
          Path()
            ..moveTo(6, 16)
            ..cubicTo(-1, 14, 2, 5, 8, 7)
            ..cubicTo(10, 0, 18, 0, 20, 7)
            ..cubicTo(26, 5, 29, 14, 22, 16)
            ..lineTo(22, 20)
            ..lineTo(6, 20)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(6, 20)
            ..lineTo(6, 23)
            ..quadraticBezierTo(14, 26, 22, 23)
            ..lineTo(22, 20),
          stroke,
        );
        if (!filled) {
          line(11, 15, 11, 19);
          line(17, 15, 17, 19);
        }
      case KitchenSymbol.basket:
        line(7, 11, 12, 4);
        line(21, 11, 16, 4);
        shape(
          Path()
            ..moveTo(2, 11)
            ..lineTo(26, 11)
            ..lineTo(22, 24)
            ..lineTo(6, 24)
            ..close(),
        );
        line(11, 16, 11, 20);
        line(17, 16, 17, 20);
      case KitchenSymbol.planner:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 6, 22, 19),
            const Radius.circular(4),
          ),
          stroke,
        );
        line(4, 12, 24, 12);
        line(9, 3, 9, 8);
        line(19, 3, 19, 8);
        canvas.drawPath(
          Path()
            ..moveTo(10, 18)
            ..lineTo(13, 21)
            ..lineTo(18, 16),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_KitchenPainter old) =>
      old.color != color || old.symbol != symbol || old.filled != filled;
}
