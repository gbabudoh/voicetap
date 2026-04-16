import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:voicetap/utils/theme.dart';

class DynamicAura extends StatefulWidget {
  final Widget child;
  const DynamicAura({super.key, required this.child});

  @override
  State<DynamicAura> createState() => _DynamicAuraState();
}

class _DynamicAuraState extends State<DynamicAura> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(color: AppTheme.obsidian),
        // Use RepaintBoundary to isolate repaints
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return CustomPaint(
                painter: AuraPainter(
                  animationValue: _controller.value,
                  primaryColor: AppTheme.primary,
                  secondaryColor: AppTheme.secondary,
                ),
                size: Size.infinite,
              );
            },
          ),
        ),
        widget.child,
      ],
    );
  }
}

// Custom painter for better performance
class AuraPainter extends CustomPainter {
  final double animationValue;
  final Color primaryColor;
  final Color secondaryColor;

  AuraPainter({
    required this.animationValue,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Primary gradient blob
    final primaryPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          primaryColor.withOpacity(0.15),
          primaryColor.withOpacity(0),
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(
          -100 + (100 * animationValue),
          -100 + (50 * animationValue),
        ),
        radius: 200,
      ));

    canvas.drawCircle(
      Offset(
        -100 + (100 * animationValue),
        -100 + (50 * animationValue),
      ),
      200,
      primaryPaint,
    );

    // Secondary gradient blob
    final secondaryPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          secondaryColor.withOpacity(0.1),
          secondaryColor.withOpacity(0),
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(
          size.width + 100 - (50 * animationValue),
          size.height + 150 - (100 * (1 - animationValue)),
        ),
        radius: 250,
      ));

    canvas.drawCircle(
      Offset(
        size.width + 100 - (50 * animationValue),
        size.height + 150 - (100 * (1 - animationValue)),
      ),
      250,
      secondaryPaint,
    );
  }

  @override
  bool shouldRepaint(AuraPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const GlassContainer({
    super.key,
    required this.child,
    this.blur = 15.0,
    this.opacity = 0.05,
    this.borderRadius = 24.0,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(opacity),
              borderRadius: BorderRadius.circular(borderRadius),
              border: opacity > 0 ? Border.all(
                color: Colors.white.withOpacity(0.1),
                width: 1.5,
              ) : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
