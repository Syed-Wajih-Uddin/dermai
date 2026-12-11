import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

// =====================================================================================
//  Animation / effects toolkit (pure Flutter, no extra packages)
// =====================================================================================

/// Fades and slides a child in the first time it appears. Use `delay` to stagger lists.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset from;
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.from = const Offset(0, .06),
  });
  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool _on = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) setState(() => _on = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSlide(
        offset: _on ? Offset.zero : widget.from,
        duration: widget.duration,
        curve: Curves.easeOutQuart,
        child: AnimatedOpacity(
          opacity: _on ? 1 : 0,
          duration: widget.duration,
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Wraps every widget in a FadeSlideIn with an increasing delay.
List<Widget> stagger(List<Widget> kids, {int stepMs = 80}) => [
      for (int i = 0; i < kids.length; i++)
        FadeSlideIn(
          delay: Duration(milliseconds: math.min(i, 8) * stepMs),
          child: kids[i],
        ),
    ];

/// A ListView whose children appear one after another.
class StaggerView extends StatelessWidget {
  final List<Widget> children;
  final int stepMs;
  const StaggerView({super.key, required this.children, this.stepMs = 80});
  @override
  Widget build(BuildContext context) =>
      ListView(children: stagger(children, stepMs: stepMs));
}

/// Number that counts up from 0 to `value`.
class CountUp extends StatelessWidget {
  final num value;
  final int decimals;
  final String suffix;
  final TextStyle? style;
  const CountUp({
    super.key,
    required this.value,
    this.decimals = 0,
    this.suffix = '',
    this.style,
  });
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: value.toDouble()),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text(
          '${v.toStringAsFixed(decimals)}$suffix',
          style: style,
        ),
      );
}

/// Lifts its child slightly when the mouse hovers (web / desktop).
class HoverLift extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final double lift;
  const HoverLift({
    super.key,
    required this.child,
    this.enabled = true,
    this.lift = 4,
  });
  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) {
          if (widget.enabled) setState(() => _hover = true);
        },
        onExit: (_) {
          if (widget.enabled) setState(() => _hover = false);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _hover ? -widget.lift : 0, 0),
          child: AnimatedScale(
            scale: _hover ? 1.005 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: widget.child,
          ),
        ),
      );
}

// ------------------------------------------------------------------ skeleton loaders
class Skeleton extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF1F2B32) : const Color(0xFFE8EEF0);
    final highlight = dark ? const Color(0xFF2C3E4A) : const Color(0xFFF6FAFB);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final v = _c.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.5 + 3 * v, 0),
              end: Alignment(-0.5 + 3 * v, 0),
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF172125) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? Colors.white10 : const Color(0xFFE1EBED),
        ),
      ),
      child: const Row(children: [
        Skeleton(width: 56, height: 56, radius: 14),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton(width: 190, height: 14),
              SizedBox(height: 10),
              Skeleton(height: 11),
              SizedBox(height: 8),
              Skeleton(width: 120, height: 11),
            ],
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ decorative backgrounds
/// Slowly drifting translucent shapes.
class FloatingShapes extends StatefulWidget {
  final Color color;
  final int count;
  final double strength;
  const FloatingShapes({
    super.key,
    this.color = Colors.white,
    this.count = 5,
    this.strength = 1,
  });
  @override
  State<FloatingShapes> createState() => _FloatingShapesState();
}

class _FloatingShapesState extends State<FloatingShapes>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  )..repeat();

  static const _xs = [.08, .82, .50, .22, .92, .66];
  static const _ys = [.18, .10, .72, .86, .58, .38];
  static const _sizes = [96.0, 150.0, 74.0, 118.0, 64.0, 104.0];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (context, box) {
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value * 2 * math.pi;
              return Stack(children: [
                for (int i = 0; i < math.min(widget.count, _xs.length); i++)
                  Positioned(
                    left: _xs[i] * box.maxWidth + math.sin(t + i * 1.3) * 24,
                    top: _ys[i] * box.maxHeight + math.cos(t + i * 0.9) * 20,
                    child: Transform.rotate(
                      angle: math.sin(t * .5 + i) * .35,
                      child: Container(
                        width: _sizes[i],
                        height: _sizes[i],
                        decoration: BoxDecoration(
                          color: widget.color.withOpacity(
                            (i.isEven ? .07 : .05) * widget.strength,
                          ),
                          shape:
                              i.isEven ? BoxShape.circle : BoxShape.rectangle,
                          borderRadius: i.isEven
                              ? null
                              : BorderRadius.circular(_sizes[i] * .32),
                        ),
                      ),
                    ),
                  ),
              ]);
            },
          );
        }),
      );
}

/// A gradient whose direction slowly breathes.
class AnimatedGradientBox extends StatefulWidget {
  final Widget? child;
  final List<Color> colors;
  final BorderRadius? borderRadius;
  final Duration period;
  const AnimatedGradientBox({
    super.key,
    required this.colors,
    this.child,
    this.borderRadius,
    this.period = const Duration(seconds: 9),
  });
  @override
  State<AnimatedGradientBox> createState() => _AnimatedGradientBoxState();
}

class _AnimatedGradientBoxState extends State<AnimatedGradientBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period)
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              gradient: LinearGradient(
                begin: Alignment(-1 + .8 * t, -1),
                end: Alignment(1 - .8 * t, 1),
                colors: widget.colors,
              ),
            ),
            child: child,
          );
        },
      );
}

// ------------------------------------------------------------------ ECG heartbeat line
class EcgLine extends StatefulWidget {
  final Color color;
  const EcgLine({super.key, this.color = AppColors.mint});
  @override
  State<EcgLine> createState() => _EcgLineState();
}

class _EcgLineState extends State<EcgLine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _EcgPainter(_c.value, widget.color),
          size: Size.infinite,
        ),
      );
}

class _EcgPainter extends CustomPainter {
  final double t;
  final Color color;
  _EcgPainter(this.t, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final path = Path();
    final mid = size.height / 2;
    final beat = size.width / 4;
    path.moveTo(0, mid);
    for (int i = 0; i < 4; i++) {
      final x = i * beat;
      path.lineTo(x + beat * .20, mid);
      path.lineTo(x + beat * .28, mid - size.height * .12);
      path.lineTo(x + beat * .34, mid);
      path.lineTo(x + beat * .44, mid + size.height * .10);
      path.lineTo(x + beat * .50, mid - size.height * .48);
      path.lineTo(x + beat * .56, mid + size.height * .32);
      path.lineTo(x + beat * .62, mid);
      path.lineTo(x + beat * .78, mid - size.height * .16);
      path.lineTo(x + beat * .88, mid);
      path.lineTo(x + beat, mid);
    }

    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..color = color.withOpacity(.2);
    canvas.drawPath(path, faint);

    final metric = path.computeMetrics().first;
    final len = metric.length;
    final head = len * t;
    final trailStart = math.max(0.0, head - len * .32);

    final trail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withOpacity(.45);
    canvas.drawPath(metric.extractPath(trailStart, head), trail);

    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4);
    final tail = math.max(0.0, head - len * .10);
    canvas.drawPath(metric.extractPath(tail, head), glow);

    final headPoint = metric.getTangentForOffset(head);
    if (headPoint != null) {
      final dotPaint = Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(headPoint.position, 5, dotPaint);
      canvas.drawCircle(headPoint.position, 2.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _EcgPainter old) =>
      old.t != t || old.color != color;
}

// ------------------------------------------------------------------ small animated indicators
class TypingDots extends StatefulWidget {
  final Color color;
  const TypingDots({super.key, this.color = AppColors.teal});
  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                child: Transform.translate(
                  offset: Offset(
                    0,
                    -5 *
                        math.max(
                            0.0, math.sin(2 * math.pi * (_c.value - i * .18))),
                  ),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: widget.color.withOpacity(
                        .5 +
                            .5 *
                                math.max(
                                    0.0,
                                    math.sin(
                                        2 * math.pi * (_c.value - i * .18))),
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// A dot with an expanding ring (live / online / alert).
class PulseDot extends StatefulWidget {
  final Color color;
  final double size;
  const PulseDot({super.key, this.color = AppColors.low, this.size = 9});
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size * 2.4,
        height: widget.size * 2.4,
        child: Stack(alignment: Alignment.center, children: [
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value;
              return Stack(alignment: Alignment.center, children: [
                Container(
                  width: widget.size * (1 + 1.6 * v),
                  height: widget.size * (1 + 1.6 * v),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withOpacity((1 - v) * .32),
                  ),
                ),
                if (v > .3)
                  Container(
                    width: widget.size * (1 + 1.0 * (v - .3)),
                    height: widget.size * (1 + 1.0 * (v - .3)),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withOpacity((1 - (v - .3)) * .18),
                    ),
                  ),
              ]);
            },
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withOpacity(.6),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ]),
      );
}

/// Gently floats its child up and down.
class FloatY extends StatefulWidget {
  final Widget child;
  final double amplitude;
  const FloatY({super.key, required this.child, this.amplitude = 6});
  @override
  State<FloatY> createState() => _FloatYState();
}

class _FloatYState extends State<FloatY> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            0,
            math.sin(_c.value * 2 * math.pi) * widget.amplitude,
          ),
          child: child,
        ),
      );
}

/// App logo with a breathing glow.
class BrandMark extends StatefulWidget {
  final double size;
  const BrandMark({super.key, this.size = 28});
  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          return Container(
            padding: EdgeInsets.all(widget.size * .32),
            decoration: BoxDecoration(
              gradient: AppColors.gradient,
              borderRadius: BorderRadius.circular(widget.size * .55),
              boxShadow: [
                BoxShadow(
                  color: AppColors.mint.withOpacity(.28 + .2 * v),
                  blurRadius: 12 + 18 * v,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: AppColors.teal.withOpacity(.15 + .12 * v),
                  blurRadius: 24 + 26 * v,
                  spreadRadius: -2,
                ),
              ],
            ),
            child: Icon(
              Icons.health_and_safety_rounded,
              color: Colors.white,
              size: widget.size,
            ),
          );
        },
      );
}

// ------------------------------------------------------------------ AI scan effect
/// Laser line + corner brackets over an image while the AI analyses it.
class ScanOverlay extends StatefulWidget {
  final Color color;
  const ScanOverlay({super.key, this.color = AppColors.mint});
  @override
  State<ScanOverlay> createState() => _ScanOverlayState();
}

class _ScanOverlayState extends State<ScanOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final eased = Curves.easeInOut.transform(_c.value);
            final y = eased * math.max(0.0, box.maxHeight - 4);
            return Stack(children: [
              Positioned.fill(
                child: Container(color: widget.color.withOpacity(.06)),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: y,
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      Colors.transparent,
                      widget.color,
                      widget.color,
                      Colors.transparent,
                    ]),
                    boxShadow: [
                      BoxShadow(
                        color: widget.color.withOpacity(.9),
                        blurRadius: 20,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: y - 8,
                child: Container(
                  height: 20,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        widget.color.withOpacity(.0),
                        widget.color.withOpacity(.18),
                        widget.color.withOpacity(.0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: _BracketPainter(widget.color)),
              ),
            ]);
          },
        );
      });
}

class _BracketPainter extends CustomPainter {
  final Color color;
  _BracketPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withOpacity(.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    const l = 28.0, m = 10.0;
    final w = size.width, h = size.height;
    final paths = [
      Path()
        ..moveTo(m, m + l)
        ..lineTo(m, m)
        ..lineTo(m + l, m),
      Path()
        ..moveTo(w - m - l, m)
        ..lineTo(w - m, m)
        ..lineTo(w - m, m + l),
      Path()
        ..moveTo(m, h - m - l)
        ..lineTo(m, h - m)
        ..lineTo(m + l, h - m),
      Path()
        ..moveTo(w - m - l, h - m)
        ..lineTo(w - m, h - m)
        ..lineTo(w - m, h - m - l),
    ];
    for (final path in paths) {
      canvas.drawPath(path, shadowPaint);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _BracketPainter old) => old.color != color;
}

// ------------------------------------------------------------------ before / after slider
class CompareSlider extends StatefulWidget {
  final Widget before;
  final Widget after;
  final String beforeLabel;
  final String afterLabel;
  const CompareSlider({
    super.key,
    required this.before,
    required this.after,
    this.beforeLabel = 'Original',
    this.afterLabel = 'Heatmap',
  });
  @override
  State<CompareSlider> createState() => _CompareSliderState();
}

class _CompareSliderState extends State<CompareSlider> {
  double _pos = .5;

  Widget _tag(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24, width: 1),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;

        void move(double dx) => setState(
            () => _pos = w <= 0 ? .5 : math.min(1.0, math.max(0.0, dx / w)));

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => move(d.localPosition.dx),
          onTapDown: (d) => move(d.localPosition.dx),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(children: [
              // Layer 1 — AFTER fills the whole frame (heatmap visible everywhere)
              Positioned.fill(child: widget.after),

              // Layer 2 — BEFORE clipped to the left `_pos` fraction
              // A CustomClipper<Rect> guarantees real clipping. Align+widthFactor
              // is silently ignored under Positioned.fill's tight constraints.
              Positioned.fill(
                child: ClipRect(
                  clipper: _LeftClipper(_pos),
                  child: widget.before,
                ),
              ),

              // Layer 3 — divider line
              Positioned(
                left: _pos * w - 1.5,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 3,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
              ),

              // Layer 4 — handle
              Positioned(
                left: _pos * w - 22,
                top: h / 2 - 22,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.teal.withOpacity(.3),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(.35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.compare_arrows_rounded,
                    color: AppColors.teal,
                    size: 22,
                  ),
                ),
              ),

              // Layer 5 — corner labels
              Positioned(left: 10, top: 10, child: _tag(widget.beforeLabel)),
              Positioned(right: 10, top: 10, child: _tag(widget.afterLabel)),
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: Center(child: _tag('Drag to compare')),
              ),
            ]),
          ),
        );
      });
}

/// Clips its child to the leftmost `fraction` of its width.
/// Unlike `Align(widthFactor: …)` under tight constraints, this actually clips.
class _LeftClipper extends CustomClipper<Rect> {
  final double fraction;
  _LeftClipper(this.fraction);
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);
  @override
  bool shouldReclip(_LeftClipper old) => old.fraction != fraction;
}
