import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Draw the mark at the display resolution, including on small kiosk headers.
class StoreLogo extends StatelessWidget {
  const StoreLogo({this.width = 86, super.key});
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Andromeda POS logo',
    child: CustomPaint(
      size: Size(width, width * .8),
      painter: const _PlanetPainter(),
    ),
  );
}

class _PlanetPainter extends CustomPainter {
  const _PlanetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    const gold = Color(0xffeb921b);
    final stars = Paint()..color = gold;
    final constellation = Path()
      ..moveTo(9, 29)
      ..lineTo(21, 12)
      ..lineTo(40, 7);
    canvas.drawPath(
      constellation,
      Paint()
        ..color = gold
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(const Offset(9, 29), 3.4, stars);
    canvas.drawCircle(const Offset(40, 7), 3.1, stars);
    canvas.drawPath(
      Path()
        ..moveTo(21, 1)
        ..quadraticBezierTo(23, 10, 32, 12)
        ..quadraticBezierTo(23, 14, 21, 23)
        ..quadraticBezierTo(19, 14, 10, 12)
        ..quadraticBezierTo(19, 10, 21, 1)
        ..close(),
      stars,
    );

    canvas.translate(51, 45);
    canvas.rotate(-.37);
    const ring = Rect.fromLTRB(-48, -11, 48, 11);
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = gold;
    canvas.drawArc(ring, math.pi, math.pi, false, orbit);

    final disc = Path()..addOval(const Rect.fromLTRB(-29, -29, 29, 29));
    canvas.drawPath(disc, Paint()..color = const Color(0xff11584f));
    canvas.save();
    canvas.clipPath(disc);
    canvas.drawCircle(
      const Offset(-4, -7),
      29,
      Paint()..color = const Color(0xff198171),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-32, -11)
        ..cubicTo(-14, 2, -1, -26, 32, -8)
        ..lineTo(32, -15)
        ..cubicTo(1, -34, -11, -9, -32, -19)
        ..close(),
      Paint()..color = const Color(0xff75c9ae),
    );
    canvas.drawArc(
      ring,
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = Colors.white,
    );
    canvas.restore();
    canvas.drawArc(ring, 0, math.pi, false, orbit);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanetPainter oldDelegate) => false;
}
