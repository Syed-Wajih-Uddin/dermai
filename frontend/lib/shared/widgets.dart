import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/config.dart';
import '../core/helpers.dart';
import '../core/theme.dart';
import 'fx.dart';

export 'fx.dart';

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// Rounded surface used everywhere. Lifts on hover when it is tappable.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? color;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.gradient,
    this.color,
  });
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final card = Container(
      decoration: BoxDecoration(
        color: gradient == null
            ? (color ?? (dark ? const Color(0xFF172125) : Colors.white))
            : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? Colors.white10 : const Color(0xFFE1EBED),
        ),
        boxShadow: dark
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ]
            : [
                const BoxShadow(
                  color: Color(0x140A4F5C),
                  blurRadius: 26,
                  offset: Offset(0, 10),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return onTap == null ? card : HoverLift(child: card);
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.icon, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          if (icon != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.teal.withOpacity(.20),
                    AppColors.mint.withOpacity(.06),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: AppColors.teal.withOpacity(.14)),
              ),
              child: Icon(icon, size: 18, color: AppColors.teal),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2),
            ),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Title + body inside an AppCard.
class Panel extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget child;
  final Widget? trailing;
  const Panel({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
  });
  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(title, icon: icon, trailing: trailing),
            child,
          ],
        ),
      );
}

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? caption;
  final VoidCallback? onTap;
  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color = AppColors.teal,
    this.caption,
    this.onTap,
  });

  Widget _value(BuildContext context) {
    final style = Theme.of(context)
        .textTheme
        .headlineSmall
        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5);
    final isPct = value.endsWith('%');
    final raw = isPct ? value.substring(0, value.length - 1) : value;
    final n = num.tryParse(raw);
    if (n == null) return Text(value, style: style);
    final decimals = raw.contains('.') ? raw.split('.').last.length : 0;
    return CountUp(
      value: n,
      decimals: decimals,
      suffix: isPct ? '%' : '',
      style: style,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return AppCard(
      onTap: onTap,
      child: Stack(children: [
        Positioned(
          top: -40,
          right: -40,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                color.withOpacity(.12),
                Colors.transparent,
              ]),
            ),
          ),
        ),
        Row(children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color,
                  Color.lerp(color, Colors.white, .38)!,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 27),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _value(context),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: TextStyle(
                    color: hint,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: color.withOpacity(.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        caption!,
                        style: TextStyle(
                          color: color,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Responsive grid of StatCards.
class StatGrid extends StatelessWidget {
  final List<Widget> children;
  final int maxCols;
  const StatGrid({super.key, required this.children, this.maxCols = 4});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final cols =
            math.min(maxCols, math.max(1, (box.maxWidth / 230).floor()));
        final w = (box.maxWidth - (cols - 1) * 16) / cols;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (int i = 0; i < children.length; i++)
              SizedBox(
                width: w,
                child: FadeSlideIn(
                  delay: Duration(milliseconds: 60 * i),
                  child: children[i],
                ),
              ),
          ],
        );
      });
}

class TwoCol extends StatelessWidget {
  final Widget left, right;
  final int leftFlex, rightFlex;
  const TwoCol({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        if (box.maxWidth < 860) {
          return Column(children: [
            left,
            const SizedBox(height: 16),
            right,
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: leftFlex, child: left),
          const SizedBox(width: 16),
          Expanded(flex: rightFlex, child: right),
        ]);
      });
}

/// Hero banner: breathing gradient, drifting shapes and a floating icon.
class GradientBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final IconData icon;
  const GradientBanner({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    this.icon = Icons.health_and_safety_rounded,
  });
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x400E7C86),
              blurRadius: 30,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: AnimatedGradientBox(
            colors: const [
              Color(0xFF0A4F5C),
              Color(0xFF0E7C86),
              Color(0xFF14B8A6)
            ],
            child: Stack(children: [
              const Positioned.fill(child: FloatingShapes(count: 5)),
              Positioned(
                right: 22,
                top: 8,
                child: FloatY(
                  amplitude: 7,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        Colors.white.withOpacity(.10),
                        Colors.transparent,
                      ]),
                    ),
                    padding: const EdgeInsets.all(28),
                    child: Icon(
                      icon,
                      size: 118,
                      color: Colors.white.withOpacity(.18),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(28),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withOpacity(.92),
                          fontSize: 14.5,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (actions.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: actions,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

class Avatar extends StatelessWidget {
  final String? url;
  final String? name;
  final double radius;
  const Avatar({super.key, this.url, this.name, this.radius = 22});
  @override
  Widget build(BuildContext context) {
    final hasImg = url != null && url!.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(2.2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            AppColors.mint,
            AppColors.teal,
            AppColors.tealDark,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal.withOpacity(.28),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundImage: hasImg ? NetworkImage(Config.url(url)) : null,
        child: Text(
          initials(name),
          style: TextStyle(
            color: AppColors.teal,
            fontWeight: FontWeight.w800,
            fontSize: radius * .7,
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              color.withOpacity(.16),
              color.withOpacity(.06),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(.22)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ]),
      );
}

class StatusChip extends StatelessWidget {
  final String? status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) =>
      Pill(cap(status), AppColors.status(status));
}

class RiskChip extends StatelessWidget {
  final String? risk;
  const RiskChip(this.risk, {super.key});
  @override
  Widget build(BuildContext context) => Pill(
        '${cap(risk)} risk',
        AppColors.risk(risk),
        icon: risk == 'high'
            ? Icons.warning_amber_rounded
            : Icons.shield_outlined,
      );
}

class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;
  final Widget? action;
  const EmptyState(
    this.message, {
    super.key,
    this.icon = Icons.inbox_outlined,
    this.action,
  });
  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Center(
      child: FadeSlideIn(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FloatY(
              amplitude: 5,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      AppColors.mint.withOpacity(.28),
                      AppColors.teal.withOpacity(.10),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.teal.withOpacity(.15),
                      blurRadius: 24,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).cardColor,
                  ),
                  child: Icon(
                    icon,
                    size: 42,
                    color: AppColors.teal.withOpacity(.85),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: hint,
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ]),
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorView(this.message, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => EmptyState(
        message,
        icon: Icons.cloud_off_rounded,
        action: onRetry == null
            ? null
            : FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
      );
}

/// Skeleton placeholders instead of a spinner.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child:
            Column(children: [SkeletonCard(), SkeletonCard(), SkeletonCard()]),
      );
}

/// Mandatory AI disclaimer.
class Disclaimer extends StatelessWidget {
  const Disclaimer({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.medium.withOpacity(.14),
              AppColors.medium.withOpacity(.04),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.medium.withOpacity(.4)),
        ),
        child: const Row(children: [
          Icon(Icons.info_outline, size: 18, color: AppColors.medium),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              Config.disclaimer,
              style: TextStyle(fontSize: 12.5, height: 1.45),
            ),
          ),
        ]),
      );
}

/// Circular confidence meter that sweeps up and counts.
class ConfidenceRing extends StatelessWidget {
  final double value;
  final Color color;
  final double size;
  const ConfidenceRing({
    super.key,
    required this.value,
    required this.color,
    this.size = 110,
  });
  @override
  Widget build(BuildContext context) {
    final target = math.min(1.0, math.max(0.0, value));
    final hint = Theme.of(context).hintColor;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: target),
      duration: const Duration(milliseconds: 1300),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(.22),
                  blurRadius: 20,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: v,
              strokeWidth: 10,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: color.withOpacity(.15),
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              '${(v * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: size * .24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: color,
                height: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'confidence',
              style: TextStyle(
                fontSize: size * .10,
                color: hint,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Consistent page header (title, subtitle, actions) + body that fills the remaining height.
class PageFrame extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  final bool scroll;
  const PageFrame({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.scroll = false,
  });
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FadeSlideIn(
            from: const Offset(0, .15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            subtitle!,
                            style: TextStyle(
                              color: Theme.of(context).hintColor,
                              fontSize: 13.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Wrap(spacing: 8, runSpacing: 8, children: actions),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Expanded(child: scroll ? SingleChildScrollView(child: child) : child),
        ],
      );
}

class KV extends StatelessWidget {
  final String k;
  final String? v;
  const KV(this.k, this.v, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 130,
            child: Text(
              k,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              (v == null || v!.isEmpty) ? '-' : v!,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ]),
      );
}

/// Network image with skeleton while loading, fade-in and graceful fallback.
class NetImage extends StatelessWidget {
  final String? path;
  final double? width, height;
  final BoxFit fit;
  final double radius;
  const NetImage(
    this.path, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 12,
  });
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: (path == null || path!.isEmpty)
            ? Container(
                width: width,
                height: height,
                color: Colors.black12,
                child: const Icon(Icons.image_not_supported_outlined),
              )
            : Image.network(
                Config.url(path),
                width: width,
                height: height,
                fit: fit,
                frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOut,
                  child: child,
                ),
                loadingBuilder: (context, w, p) => p == null
                    ? w
                    : Skeleton(
                        width: width, height: height ?? 80, radius: radius),
                errorBuilder: (context, e, s) => Container(
                  width: width,
                  height: height,
                  color: Colors.black12,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
      );
}

// ---------- shared list tiles ----------
class PredTile extends StatelessWidget {
  final M p;
  final bool showPatient;
  const PredTile(this.p, {super.key, this.showPatient = false});
  @override
  Widget build(BuildContext context) {
    final risk = p['riskLevel'] as String?;
    final riskColor = AppColors.risk(risk);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.go('/prediction/${p['_id']}'),
      child: Row(children: [
        Stack(children: [
          NetImage(p['imageUrl'], width: 64, height: 64, radius: 14),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: riskColor,
                shape: BoxShape.circle,
                border:
                    Border.all(color: Theme.of(context).cardColor, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: riskColor.withOpacity(.55),
                    blurRadius: 5,
                  ),
                ],
              ),
            ),
          ),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              p['predictedDisease'] ?? '-',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              [
                if (showPatient && p['patient'] is Map)
                  p['patient']['fullName'],
                fmtDateTime(p['createdAt']),
                pct(p['confidence'] as num?),
              ].join('  •  '),
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              RiskChip(risk),
              StatusChip(
                  p['reviewStatus'] == 'reviewed' ? 'reviewed' : 'pending'),
              if (p['highRiskAlert'] == true)
                const Pill('Safety alert', AppColors.high,
                    icon: Icons.notification_important_rounded),
              if (p['demoModel'] == true) const Pill('DEMO', AppColors.unknown),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Theme.of(context).hintColor.withOpacity(.6),
          ),
        ),
      ]),
    );
  }
}

class ApptTile extends StatelessWidget {
  final M a;
  final bool showPatient;
  final List<Widget> actions;
  const ApptTile(
    this.a, {
    super.key,
    this.showPatient = false,
    this.actions = const [],
  });
  @override
  Widget build(BuildContext context) {
    final who = asMap(showPatient ? a['patient'] : a['doctor']);
    final slot = a['slot'] is Map ? asMap(a['slot']) : <String, dynamic>{};
    final time =
        slot.isEmpty ? '' : '  •  ${slot['startTime']} - ${slot['endTime']}';
    final hint = Theme.of(context).hintColor;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(url: who['profilePicture'], name: who['fullName']),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                showPatient
                    ? (who['fullName'] ?? 'Patient')
                    : 'Dr. ${who['fullName'] ?? ''}',
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Row(children: [
                Icon(Icons.event_rounded, size: 13, color: hint),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    '${fmtDay(a['date'])}$time',
                    style: TextStyle(
                        color: hint, fontSize: 12, fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          StatusChip(a['status']),
        ]),
        if ((a['reason'] ?? '').toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: hint.withOpacity(.06),
                borderRadius: BorderRadius.circular(8),
              ),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.notes_rounded, size: 13, color: hint),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${a['reason']}',
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ]),
            ),
          ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: actions),
          ),
      ]),
    );
  }
}
