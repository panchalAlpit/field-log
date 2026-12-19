import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

const ink = Color(0xff373438),
    accent = Color(0xffdf3c08),
    paper = Color(0xfff5f4f2),
    success = Color(0xff45413e),
    outline = Color(0xff807b77),
    active = Color(0xffb63209),
    muted = Color(0xff5d5956),
    pending = Color(0xffa9310a);
const title = TextStyle(
  fontSize: 20,
  fontWeight: FontWeight.w600,
  letterSpacing: -.6,
  color: ink,
);
const label = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink);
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
        colors: [Color(0xffe4e3e2), paper, Color(0xffe1e0df)],
      ),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.84, -.72),
          radius: .8,
          colors: [Color(0x40ffcca6), Color(0x00ffad80)],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-1, .12),
            radius: .95,
            colors: [Color(0x75b7b5b3), Color(0x00b7b5b3)],
          ),
        ),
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
  );
}

class Glass extends StatelessWidget {
  final Widget child;
  final bool hero;
  final double radius, padding;
  const Glass({
    super.key,
    required this.child,
    this.radius = 21,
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
              color: hero ? const Color(0xf0ffffff) : const Color(0xd2ffffff),
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hero
                  ? const [Color(0xf0ffffff), Color(0x9cfffdfa)]
                  : const [Color(0xd2ffffff), Color(0x92ffffff)],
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
      borderRadius: BorderRadius.circular(32),
      color: const Color(0xf2ffffff),
      border: Border.all(color: Colors.white, width: 1.5),
      boxShadow: const [
        BoxShadow(
          blurRadius: 22,
          offset: Offset(0, 6),
          color: Color(0x1a373438),
        ),
      ],
    ),
    child: FilledButton.icon(
      onPressed: action,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.w600,
          fontSize: 17,
        ),
      ),
      icon: CircleAvatar(
        radius: 19,
        backgroundColor: const Color(0xfffa7908),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
      label: Text(text),
    ),
  );
}

class SyncDial extends StatelessWidget {
  final int total, sent;
  const SyncDial({required this.total, required this.sent, super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$sent of $total visits synced for this date',
    child: ExcludeSemantics(
      child: SizedBox.square(
        dimension: 84,
        child: CustomPaint(
          painter: _ProgressArc(total == 0 ? 0 : sent / total),
          child: Center(
            child: SizedBox(
              width: 54,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$sent/$total',
                      style: title.copyWith(fontSize: 18, letterSpacing: -.5),
                    ),
                    const Text(
                      'Synced',
                      style: TextStyle(
                        fontSize: 12,
                        color: muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ProgressArc extends CustomPainter {
  final double fraction;
  const _ProgressArc(this.fraction);
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(5);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffdedbd8);
    canvas.drawOval(bounds, pen);
    if (fraction > 0) {
      pen.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffffa409), accent],
      ).createShader(bounds);
      canvas.drawArc(bounds, -math.pi / 2, 2 * math.pi * fraction, false, pen);
    }
  }

  @override
  bool shouldRepaint(_ProgressArc oldDelegate) =>
      oldDelegate.fraction != fraction;
}
