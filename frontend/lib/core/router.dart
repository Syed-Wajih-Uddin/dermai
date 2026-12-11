import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/admin/admin_pages.dart';
import '../features/auth/auth_screens.dart';
import '../features/common/chat_page.dart';
import '../features/common/common_pages.dart';
import '../features/doctor/doctor_pages.dart';
import '../features/patient/patient_pages.dart';
import '../features/prediction/result_page.dart';
import '../shared/fx.dart';
import '../shared/shell.dart';
import 'auth.dart';
import 'theme.dart';

/// Minimum splash display time so the user can see the entrance animation.
final _splashDoneProvider = StateProvider<bool>((ref) => false);

Page<void> _page(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (context, animation, secondary, w) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position:
                Tween<Offset>(begin: const Offset(0, .025), end: Offset.zero)
                    .animate(curved),
            child: w,
          ),
        );
      },
    );

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authProvider, (_, __) => refresh.value++);
  ref.listen<bool>(_splashDoneProvider, (_, __) => refresh.value++);

  Future.microtask(() async {
    await Future.delayed(const Duration(milliseconds: 2800));
    if (!ref.read(_splashDoneProvider)) {
      ref.read(_splashDoneProvider.notifier).state = true;
    }
  });

  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final a = ref.read(authProvider);
      final splashDone = ref.read(_splashDoneProvider);
      final loc = state.matchedLocation;
      final authPage = ['/login', '/register', '/forgot'].contains(loc);

      // Hold on splash until BOTH auth is resolved AND the minimum timer elapsed.
      if (!a.ready || !splashDone) {
        return loc == '/splash' ? null : '/splash';
      }
      if (a.user == null) return authPage ? null : '/login';
      final home = '/${a.role}';
      if (authPage || loc == '/splash' || loc == '/') return home;
      for (final r in ['patient', 'doctor', 'admin']) {
        if (loc.startsWith('/$r') && r != a.role) return home;
      }
      return null;
    },
    routes: [
      GoRoute(
          path: '/splash', pageBuilder: (_, s) => _page(s, const _Splash())),
      GoRoute(
          path: '/login', pageBuilder: (_, s) => _page(s, const LoginScreen())),
      GoRoute(
          path: '/register',
          pageBuilder: (_, s) => _page(s, const RegisterScreen())),
      GoRoute(
          path: '/forgot',
          pageBuilder: (_, s) => _page(s, const ForgotScreen())),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
              path: '/patient',
              pageBuilder: (_, s) => _page(s, const PatientDashboard())),
          GoRoute(
              path: '/patient/scan',
              pageBuilder: (_, s) => _page(s, const ScanPage())),
          GoRoute(
              path: '/patient/history',
              pageBuilder: (_, s) => _page(s, const HistoryPage())),
          GoRoute(
              path: '/patient/doctors',
              pageBuilder: (_, s) => _page(s, const DoctorsPage())),
          GoRoute(
              path: '/patient/appointments',
              pageBuilder: (_, s) => _page(s, const AppointmentsPage())),
          GoRoute(
              path: '/doctor',
              pageBuilder: (_, s) => _page(s, const DoctorDashboard())),
          GoRoute(
              path: '/doctor/reviews',
              pageBuilder: (_, s) => _page(s, const ReviewsPage())),
          GoRoute(
              path: '/doctor/appointments',
              pageBuilder: (_, s) => _page(s, const AppointmentsPage())),
          GoRoute(
              path: '/doctor/slots',
              pageBuilder: (_, s) => _page(s, const SlotsPage())),
          GoRoute(
              path: '/doctor/unknown',
              pageBuilder: (_, s) => _page(s, const UnknownPage())),
          GoRoute(
              path: '/admin',
              pageBuilder: (_, s) => _page(s, const AdminDashboard())),
          GoRoute(
              path: '/admin/approvals',
              pageBuilder: (_, s) => _page(s, const ApprovalsPage())),
          GoRoute(
              path: '/admin/users',
              pageBuilder: (_, s) => _page(s, const UsersPage())),
          GoRoute(
              path: '/admin/records',
              pageBuilder: (_, s) => _page(s, const RecordsPage())),
          GoRoute(
              path: '/admin/unknown',
              pageBuilder: (_, s) => _page(s, const UnknownPage())),
          GoRoute(
              path: '/admin/audit',
              pageBuilder: (_, s) => _page(s, const AuditPage())),
          GoRoute(
            path: '/prediction/:id',
            pageBuilder: (_, s) => _page(
              s,
              ResultPage(
                id: s.pathParameters['id']!,
                key: ValueKey(s.pathParameters['id']),
              ),
            ),
          ),
          GoRoute(
            path: '/chat',
            pageBuilder: (_, s) =>
                _page(s, ChatPage(initialRoom: s.uri.queryParameters['room'])),
          ),
          GoRoute(
              path: '/notifications',
              pageBuilder: (_, s) => _page(s, const NotificationsPage())),
          GoRoute(
              path: '/profile',
              pageBuilder: (_, s) => _page(s, const ProfilePage())),
          GoRoute(
              path: '/knowledge',
              pageBuilder: (_, s) => _page(s, const KnowledgePage())),
        ],
      ),
    ],
  );
});

class _Splash extends StatefulWidget {
  const _Splash();
  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SizedBox.expand(
        child: AnimatedGradientBox(
          colors: const [
            Color(0xFF062F3A),
            Color(0xFF0A4F5C),
            Color(0xFF0E7C86),
            Color(0xFF14B8A6),
          ],
          child: Stack(children: [
            const Positioned.fill(child: FloatingShapes(count: 8)),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-.3, -.5),
                      radius: 1.4,
                      colors: [
                        Colors.white.withOpacity(.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── Brand mark with pulsing glow rings ────────
                    _AnimatedBrand(pulse: _pulse),
                    const SizedBox(height: 26),

                    // ── Wordmark ───────────────────────────────────
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 300),
                      child: ShaderMask(
                        shaderCallback: _wordmarkShader,
                        blendMode: BlendMode.srcIn,
                        child: Text(
                          'DermAI',
                          style: TextStyle(
                            fontSize: 46,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // ── Tagline ────────────────────────────────────
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 550),
                      child: Text(
                        'Explainable skin-health intelligence',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(.82),
                          fontSize: 14.5,
                          letterSpacing: 0.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── ECG line ───────────────────────────────────
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 700),
                      child: SizedBox(
                        width: 280,
                        height: 80,
                        child: EcgLine(color: AppColors.mint),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── Loading dots ───────────────────────────────
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 900),
                      child: _LoadingDots(),
                    ),
                    const SizedBox(height: 14),

                    // ── Loading caption ────────────────────────────
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 1100),
                      child: Text(
                        'Preparing your dashboard',
                        style: TextStyle(
                          color: Colors.white.withOpacity(.6),
                          fontSize: 12,
                          letterSpacing: 0.3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // ── Trust footer ────────────────────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 40,
              child: FadeSlideIn(
                delay: const Duration(milliseconds: 1300),
                from: const Offset(0, .4),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.06),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(.12)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded,
                            size: 13, color: AppColors.mint),
                        const SizedBox(width: 6),
                        Text(
                          'AI assists. Doctors decide.',
                          style: TextStyle(
                            color: Colors.white.withOpacity(.7),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  static Shader _wordmarkShader(Rect bounds) => const LinearGradient(
        colors: [Colors.white, AppColors.mint, Colors.white],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(bounds);
}

class _AnimatedBrand extends StatelessWidget {
  final Animation<double> pulse;
  const _AnimatedBrand({required this.pulse});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.elasticOut,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        child: child,
      ),
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, child) {
          final v = pulse.value;
          return SizedBox(
            width: 180,
            height: 180,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer pulse ring (expanding + fading)
                Container(
                  width: 110 + 60 * v,
                  height: 110 + 60 * v,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.mint.withOpacity((1 - v) * .22),
                  ),
                ),
                // Inner soft halo
                Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.mint.withOpacity(.10),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.mint.withOpacity(.4),
                        blurRadius: 30,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                // Brand mark
                const BrandMark(size: 56),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LoadingDots extends StatefulWidget {
  const _LoadingDots();
  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < 3; i++) ...[
              _dot(i),
              if (i < 2) const SizedBox(width: 8),
            ],
          ],
        );
      },
    );
  }

  Widget _dot(int index) {
    final phase = (_ctrl.value - index * 0.2) % 1.0;
    final opacity = 0.35 + 0.65 * math.max(0.0, math.sin(phase * math.pi * 2));
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: AppColors.mint.withOpacity(opacity),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.mint.withOpacity(opacity * .5),
            blurRadius: 6,
          ),
        ],
      ),
    );
  }
}
