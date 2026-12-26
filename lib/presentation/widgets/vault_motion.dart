import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';

/// Tactile micro-haptics tuned for navigation, cards, and fuel celebrations.
class VaultHaptics {
  VaultHaptics._();

  static void tap() => HapticFeedback.lightImpact();
  static void select() => HapticFeedback.selectionClick();
  static void celebrate() => HapticFeedback.mediumImpact();
}

/// 1. Rolling Odometer & Live Counter Number
class RollingCounter extends StatelessWidget {
  final double value;
  final double? begin;
  final String Function(double) formatter;
  final TextStyle? style;
  final Duration duration;
  final TextAlign? textAlign;

  const RollingCounter({
    super.key,
    required this.value,
    this.begin,
    required this.formatter,
    this.style,
    this.duration = const Duration(milliseconds: 580),
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final start = disableAnim ? value : (begin ?? 0.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: start, end: value),
      duration: disableAnim ? Duration.zero : duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(
          formatter(animatedValue),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: style,
        );
      },
    );
  }
}

/// 2A. Animated Emerald Speedometer Arc (matches your Android Home Widget)
class EmeraldGaugeRing extends StatelessWidget {
  final double progress;
  final String valueText;
  final String unitText;
  final double size;

  const EmeraldGaugeRing({
    super.key,
    required this.progress,
    required this.valueText,
    required this.unitText,
    this.size = 78,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final target = progress.clamp(0.0, 1.0);

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: disableAnim ? target : 0.0, end: target),
        duration: disableAnim
            ? Duration.zero
            : const Duration(milliseconds: 850),
        curve: Curves.easeOutCubic,
        builder: (context, animProgress, _) {
          return CustomPaint(
            painter: _GaugeRingPainter(progress: animProgress),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    valueText,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: valueText.length > 4 ? 14 : 16,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    unitText,
                    style: const TextStyle(
                      color: AppColors.emerald100,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'AVG',
                    style: TextStyle(
                      color: AppColors.slate400,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GaugeRingPainter extends CustomPainter {
  final double progress;
  const _GaugeRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 6.5;
    const pad = strokeWidth / 2 + 3.0;
    final rect = Rect.fromLTWH(
      pad,
      pad,
      size.width - pad * 2,
      size.height - pad * 2,
    );

    const startAngle = 150 * math.pi / 180;
    const totalSweep = 240 * math.pi / 180;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = AppColors.slate700.withAlpha(200);
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    if (progress > 0.005) {
      final sweep = totalSweep * progress;
      final activePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: [
            AppColors.emerald600,
            AppColors.emerald500,
            AppColors.emerald400,
          ],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(rect);
      canvas.drawArc(rect, startAngle, sweep, false, activePaint);

      final endAngle = startAngle + sweep;
      final radius = rect.width / 2;
      final center = rect.center;
      final tip = Offset(
        center.dx + radius * math.cos(endAngle),
        center.dy + radius * math.sin(endAngle),
      );

      final glowPaint = Paint()
        ..color = AppColors.emerald400.withAlpha(90)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(tip, 4.5, glowPaint);

      final dotPaint = Paint()..color = AppColors.emerald100;
      canvas.drawCircle(tip, 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_GaugeRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// 2B. Ambient Metallic Diagonal Shimmer for the Hero Card
class AmbientCardShimmer extends StatefulWidget {
  final Widget child;
  final double borderRadius;

  const AmbientCardShimmer({
    super.key,
    required this.child,
    this.borderRadius = 18,
  });

  @override
  State<AmbientCardShimmer> createState() => _AmbientCardShimmerState();
}

class _AmbientCardShimmerState extends State<AmbientCardShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (disableAnim) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  // Sweep gently across the first 30% of the cycle, then rest
                  final raw = _controller.value;
                  if (raw > 0.30) return const SizedBox.shrink();
                  final t = Curves.easeInOut.transform(raw / 0.30);
                  final slide = -1.6 + (t * 3.2);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(slide - 0.6, -1.0),
                        end: Alignment(slide + 0.6, 1.0),
                        colors: [
                          Colors.transparent,
                          Colors.white.withAlpha(24),
                          Colors.transparent,
                        ],
                        stops: const [0.25, 0.5, 0.75],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 3. Tactile Spring Bounce (uses Listener so taps & scrolls are never blocked)
class TactileBounce extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final bool enabled;

  const TactileBounce({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  @override
  State<TactileBounce> createState() => _TactileBounceState();
}

class _TactileBounceState extends State<TactileBounce> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// 4. Staggered Card Glide-In for Dashboard & Lists
class StaggeredEntrance extends StatefulWidget {
  final int index;
  final Widget child;
  final int stepDelayMs;

  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.stepDelayMs = 55,
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }

    final delayMs = (widget.index * widget.stepDelayMs).clamp(0, 420);
    if (delayMs == 0) {
      _controller.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// 5. "Fuel Logged!" Micro-Celebration Pop with Custom-Painted Spark Burst
class FuelCelebrationOverlay {
  FuelCelebrationOverlay._();

  static OverlayEntry? _activeEntry;

  static void show({
    required OverlayState overlay,
    required String headline,
    required String subtitle,
  }) {
    _activeEntry?.remove();
    _activeEntry = null;

    VaultHaptics.celebrate();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _FuelCelebrationToast(
        headline: headline,
        subtitle: subtitle,
        onDismissed: () {
          if (_activeEntry == entry) {
            _activeEntry = null;
          }
          if (entry.mounted) {
            entry.remove();
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _FuelCelebrationToast extends StatefulWidget {
  final String headline;
  final String subtitle;
  final VoidCallback onDismissed;

  const _FuelCelebrationToast({
    required this.headline,
    required this.subtitle,
    required this.onDismissed,
  });

  @override
  State<_FuelCelebrationToast> createState() => _FuelCelebrationToastState();
}

class _FuelCelebrationToastState extends State<_FuelCelebrationToast>
    with TickerProviderStateMixin {
  late final AnimationController _popCtrl;
  late final AnimationController _sparkCtrl;
  Timer? _autoHideTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _popCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _sparkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    );

    _popCtrl.forward();
    _sparkCtrl.forward();

    _autoHideTimer = Timer(const Duration(milliseconds: 2500), _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoHideTimer?.cancel();
    await _popCtrl.reverse();
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    _popCtrl.dispose();
    _sparkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final popScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _popCtrl, curve: Curves.easeOutBack),
    );
    final popSlide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _popCtrl, curve: Curves.easeOutCubic));

    return Positioned(
      top: topInset + 14,
      left: 20,
      right: 20,
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: GestureDetector(
            onTap: _dismiss,
            child: FadeTransition(
              opacity: _popCtrl,
              child: SlideTransition(
                position: popSlide,
                child: ScaleTransition(
                  scale: popScale,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      if (!disableAnim)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _sparkCtrl,
                              builder: (_, __) => CustomPaint(
                                painter: _SparkBurstPainter(
                                  progress: _sparkCtrl.value,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.slate900, AppColors.emerald900],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.emerald400.withAlpha(180),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.emerald500.withAlpha(65),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.emerald500.withAlpha(55),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.local_gas_station_rounded,
                                color: AppColors.emerald400,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.headline,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    widget.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.emerald100,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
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
}

class _SparkBurstPainter extends CustomPainter {
  final double progress;
  const _SparkBurstPainter({required this.progress});

  static const _colors = [
    AppColors.emerald400,
    AppColors.emerald100,
    AppColors.amber500,
    AppColors.sky500,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final center = Offset(size.width / 2, size.height / 2);
    const sparkCount = 14;

    for (int i = 0; i < sparkCount; i++) {
      final angle = (2 * math.pi / sparkCount) * i + (i.isEven ? 0.14 : -0.08);
      final rx = (size.width * 0.45) + (eased * (i.isEven ? 42.0 : 28.0));
      final ry = (size.height * 0.42) + (eased * (i.isEven ? 34.0 : 22.0));

      final dx = center.dx + math.cos(angle) * rx;
      final dy = center.dy + math.sin(angle) * ry;
      final radius = (i.isEven ? 3.8 : 2.6) * (1.0 - progress * 0.45);

      final paint = Paint()
        ..color = _colors[i % _colors.length].withAlpha((fade * 255).round());
      canvas.drawCircle(Offset(dx, dy), radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SparkBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}