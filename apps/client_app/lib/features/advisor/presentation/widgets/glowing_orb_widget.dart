import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/config/app_branding.dart';

enum OrbAnimationState {
  idle,
  listening,
  thinking,
  speaking,
}

/// Hardware-Accelerated Custom Shader & Radial Canvas Orb for Financial Advisor V4.0.
class GlowingOrbWidget extends StatefulWidget {
  final OrbAnimationState state;
  final double size;
  final double audioAmplitude; // 0.0 to 1.0

  const GlowingOrbWidget({
    super.key,
    this.state = OrbAnimationState.idle,
    this.size = 88,
    this.audioAmplitude = 0.0,
  });

  @override
  State<GlowingOrbWidget> createState() => _GlowingOrbWidgetState();
}

class _GlowingOrbWidgetState extends State<GlowingOrbWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final pulse = math.sin(t * 2 * math.pi);
        final ampBoost = widget.audioAmplitude * 0.22;

        double scale = 1.0 + (pulse * 0.04) + ampBoost;
        if (widget.state == OrbAnimationState.listening) {
          scale = 1.06 + (math.sin(t * 4 * math.pi) * 0.07) + ampBoost;
        } else if (widget.state == OrbAnimationState.speaking) {
          scale = 1.05 + (math.sin(t * 6 * math.pi) * 0.08) + ampBoost;
        } else if (widget.state == OrbAnimationState.thinking) {
          scale = 0.98 + (math.sin(t * 4 * math.pi) * 0.05);
        }

        return SizedBox(
          width: widget.size * 1.35,
          height: widget.size * 1.35,
          child: Center(
            child: Transform.scale(
              scale: scale,
              child: CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _OrbPainter(
                  phase: t,
                  state: widget.state,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OrbPainter extends CustomPainter {
  final double phase;
  final OrbAnimationState state;

  _OrbPainter({
    required this.phase,
    required this.state,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final brand = FiPartnerBranding.active;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    Color coreLight = brand.accentColor;
    Color coreMid = brand.primaryColor;
    Color coreDeep = brand.primaryDarkColor;

    if (state == OrbAnimationState.listening) {
      coreLight = brand.secondaryColor;
      coreMid = const Color(0xFF059669);
    } else if (state == OrbAnimationState.thinking) {
      coreLight = const Color(0xFF38BDF8);
      coreMid = brand.primaryColor;
    }

    // Outer ambient halo
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          coreLight.withOpacity(0.32),
          coreMid.withOpacity(0.10),
          Colors.transparent,
        ],
        stops: const [0.2, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.32));

    canvas.drawCircle(center, radius * 1.32, haloPaint);

    // 3D Spherical core with specular highlight offset
    final highlightOffset = Offset(
      center.dx - radius * 0.25 + (math.cos(phase * 2 * math.pi) * radius * 0.06),
      center.dy - radius * 0.28 + (math.sin(phase * 2 * math.pi) * radius * 0.06),
    );

    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (highlightOffset.dx - center.dx) / radius,
          (highlightOffset.dy - center.dy) / radius,
        ),
        radius: 0.95,
        colors: [
          const Color(0xFF7DD3FC),
          coreLight,
          coreMid,
          coreDeep,
        ],
        stops: const [0.0, 0.28, 0.68, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, spherePaint);

    // Subtle glass rim reflection
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withOpacity(0.28);
    canvas.drawCircle(center, radius - 0.8, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.state != state;
}

