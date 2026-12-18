import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

const navy = Color(0xff102749),
    cornflower = Color(0xff6495ed),
    paper = Color(0xfff3f7fe),
    success = Color(0xff006046),
    outline = Color(0xff7188aa),
    sky = Color(0xff204fa9),
    muted = Color(0xff354e70),
    amber = Color(0xff884000);
const title = TextStyle(
  fontSize: 21,
  fontWeight: FontWeight.w700,
  letterSpacing: -.6,
  color: navy,
);
const label = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: navy);
const caption = TextStyle(fontSize: 14, color: muted, height: 1.45);

class FieldBackground extends StatelessWidget {
  final Widget child;
  const FieldBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xffeaf2ff), paper, Color(0xffeff5ff)],
      ),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.9, -.68),
          radius: .85,
          colors: [Color(0x746495ed), Color(0x006495ed)],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-1, .58),
            radius: .9,
            colors: [Color(0x416495ed), Color(0x006495ed)],
          ),
        ),
        child: CustomPaint(
          painter: const Contours(),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Contours extends CustomPainter {
  const Contours();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final pen = Paint()
      ..color = const Color(0x173f71bd)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    for (final center in [
      Offset(size.width * 0.98, size.height * .19),
      Offset(-30, size.height * .78),
    ]) {
      for (int ring = 1; ring < 20; ring++) {
        final p = Path();
        for (int i = 0; i <= 100; i++) {
          final a = i * math.pi / 50;
          final r =
              (ring * 11.0 + 12) *
              (1 + .14 * math.sin(a * 3 + ring * .085) + .07 * math.cos(5 * a));
          final x = center.dx + math.cos(a) * r * 1.25,
              y = center.dy + math.sin(a) * r;
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        canvas.drawPath(p, pen);
      }
    }
  }

  @override
  bool shouldRepaint(Contours oldDelegate) => false;
}

class Glass extends StatelessWidget {
  final Widget child;
  final bool hero;
  final double radius, padding;
  const Glass({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = 18,
    this.hero = false,
  });
  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: corners,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            borderRadius: corners,
            border: Border.all(
              color: hero ? const Color(0xf0ffffff) : const Color(0xeaffffff),
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hero
                  ? const [Color(0xf0f4f9ff), Color(0xadb3d1ff)]
                  : const [Color(0xfaffffff), Color(0xd9fbfdff)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class ActionButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback? action;
  const ActionButton(this.text, this.icon, this.action, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 10, 20, 18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(19),
      gradient: const LinearGradient(colors: [Color(0xff2b60c6), sky]),
      boxShadow: const [
        BoxShadow(
          blurRadius: 22,
          offset: Offset(0, 6),
          color: Color(0x3028509d),
        ),
      ],
    ),
    child: FilledButton.icon(
      onPressed: action,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
      icon: Icon(icon),
      label: Text(text),
    ),
  );
}

class RouteArt extends StatelessWidget {
  const RouteArt({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 110,
      height: 76,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: RouteLine())),
          Positioned(
            right: 2,
            top: 0,
            child: Icon(
              Icons.location_on_rounded,
              size: 39,
              color: sky,
              shadows: const [Shadow(color: Color(0x556495ed), blurRadius: 16)],
            ),
          ),
        ],
      ),
    ),
  );
}

class RouteLine extends CustomPainter {
  const RouteLine();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(11, 58)
      ..cubicTo(18, 21, 62, 80, 53, 44)
      ..cubicTo(45, 13, 18, 28, 34, 36)
      ..cubicTo(50, 44, 69, 15, 89, 35);
    final pen = Paint()
      ..color = sky
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final metric in p.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 2.7), pen);
      }
    }
    canvas.drawCircle(
      const Offset(11, 58),
      8,
      Paint()..color = const Color(0x516495ed),
    );
    canvas.drawCircle(const Offset(11, 58), 4, Paint()..color = sky);
    canvas.drawOval(
      const Rect.fromLTWH(76, 33, 25, 7),
      pen..color = cornflower,
    );
  }

  @override
  bool shouldRepaint(RouteLine oldDelegate) => false;
}
