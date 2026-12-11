import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/auth.dart';
import '../core/helpers.dart';
import '../core/socket_service.dart';
import '../core/theme.dart';
import 'widgets.dart';

class NavItem {
  final String label, path;
  final IconData icon;
  const NavItem(this.label, this.icon, this.path);
}

const _patientNav = [
  NavItem('Dashboard', Icons.dashboard_rounded, '/patient'),
  NavItem('AI Skin Scan', Icons.document_scanner_rounded, '/patient/scan'),
  NavItem('My Results', Icons.history_rounded, '/patient/history'),
  NavItem('Find Doctors', Icons.medical_services_rounded, '/patient/doctors'),
  NavItem(
      'Appointments', Icons.event_available_rounded, '/patient/appointments'),
  NavItem('Chat', Icons.chat_bubble_rounded, '/chat'),
  NavItem('Knowledge Base', Icons.menu_book_rounded, '/knowledge'),
];
const _doctorNav = [
  NavItem('Dashboard', Icons.dashboard_rounded, '/doctor'),
  NavItem('AI Reviews', Icons.fact_check_rounded, '/doctor/reviews'),
  NavItem(
      'Appointments', Icons.event_available_rounded, '/doctor/appointments'),
  NavItem('Availability', Icons.schedule_rounded, '/doctor/slots'),
  NavItem('Unknown Cases', Icons.help_center_rounded, '/doctor/unknown'),
  NavItem('Chat', Icons.chat_bubble_rounded, '/chat'),
  NavItem('Knowledge Base', Icons.menu_book_rounded, '/knowledge'),
];
const _adminNav = [
  NavItem('Dashboard', Icons.dashboard_rounded, '/admin'),
  NavItem('Doctor Approvals', Icons.verified_user_rounded, '/admin/approvals'),
  NavItem('Users', Icons.people_alt_rounded, '/admin/users'),
  NavItem('Records (CRUD)', Icons.table_chart_rounded, '/admin/records'),
  NavItem('Unknown Cases', Icons.help_center_rounded, '/admin/unknown'),
  NavItem('Disease Database', Icons.menu_book_rounded, '/knowledge'),
  NavItem('Chat', Icons.chat_bubble_rounded, '/chat'),
  NavItem('Audit Trail', Icons.policy_rounded, '/admin/audit'),
];

class AppShell extends ConsumerStatefulWidget {
  final String location;
  final Widget child;
  const AppShell({super.key, required this.location, required this.child});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _key = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    ref.read(socketProvider).notifications.stream.listen((n) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${n['title']}: ${n['message']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
        action: n['link'] != null
            ? SnackBarAction(
                label: 'OPEN',
                onPressed: () => context.go(n['link']),
              )
            : null,
      ));
    });
  }

  List<NavItem> _nav(String role) => role == 'doctor'
      ? _doctorNav
      : role == 'admin'
          ? _adminNav
          : _patientNav;

  bool _selected(NavItem n) {
    final l = widget.location;
    if (n.path == '/patient' || n.path == '/doctor' || n.path == '/admin') {
      return l == n.path;
    }
    return l == n.path || l.startsWith('${n.path}/');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    ref.watch(socketProvider);
    final unread = ref.watch(unreadProvider);
    final user = auth.user;
    if (user == null) return const SizedBox();
    final nav = _nav(auth.role!);
    final current = nav.where(_selected).map((e) => e.label).firstOrNull ??
        (widget.location.startsWith('/notifications')
            ? 'Notifications'
            : widget.location.startsWith('/profile')
                ? 'My Profile'
                : widget.location.startsWith('/prediction')
                    ? 'Case Details'
                    : '');
    final dark = isDark(context);

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 1000;
      final sidebar = _Sidebar(
        nav: nav,
        selected: _selected,
        user: user,
        onNavigate: (p) {
          if (!wide) Navigator.of(context).maybePop();
          context.go(p);
        },
      );
      final top = _TopBar(
        title: current,
        wide: wide,
        unread: unread,
        user: user,
        onMenu: () => _key.currentState?.openDrawer(),
      );
      final body = Padding(
        padding: EdgeInsets.fromLTRB(
          wide ? 28 : 16,
          8,
          wide ? 28 : 16,
          wide ? 24 : 12,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: widget.child,
          ),
        ),
      );
      return Scaffold(
        key: _key,
        drawer: wide
            ? null
            : Drawer(
                width: 290,
                backgroundColor: Colors.transparent,
                child: sidebar,
              ),
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF0E1517), Color(0xFF101C20)]
                  : const [Color(0xFFF3F8F9), Color(0xFFE8F2F4)],
            ),
          ),
          child: Row(children: [
            if (wide) SizedBox(width: 268, child: sidebar),
            Expanded(
              child: Column(children: [
                top,
                Expanded(child: body),
              ]),
            ),
          ]),
        ),
      );
    });
  }
}

class _Sidebar extends ConsumerWidget {
  final List<NavItem> nav;
  final bool Function(NavItem) selected;
  final M user;
  final void Function(String) onNavigate;
  const _Sidebar({
    required this.nav,
    required this.selected,
    required this.user,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF05303A), Color(0xFF0A4F5C), Color(0xFF0B5E6B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(children: [
        const Positioned.fill(
          child: FloatingShapes(count: 4, strength: .7),
        ),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              child: Row(children: [
                const BrandMark(size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'DermAI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(children: [
                        const PulseDot(size: 6, color: AppColors.mint),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'AI assists, doctors decide',
                            style: TextStyle(
                              color: Colors.white.withOpacity(.65),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ]),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  Colors.transparent,
                  Colors.white.withOpacity(.15),
                  Colors.transparent,
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (int i = 0; i < nav.length; i++)
                    FadeSlideIn(
                      delay: Duration(milliseconds: 60 * i),
                      from: const Offset(-.15, 0),
                      child: _NavTile(
                        item: nav[i],
                        selected: selected(nav[i]),
                        onTap: () => onNavigate(nav[i].path),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withOpacity(.12),
                    Colors.white.withOpacity(.06),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withOpacity(.14)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(.18),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppColors.mint, AppColors.teal],
                    ),
                  ),
                  child: Avatar(
                    url: user['profilePicture'],
                    name: user['fullName'],
                    radius: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['fullName'] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          cap(user['role']),
                          style: TextStyle(
                            color: Colors.white.withOpacity(.85),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Log out',
                  icon: Icon(
                    Icons.logout_rounded,
                    color: Colors.white.withOpacity(.7),
                    size: 20,
                  ),
                  onPressed: () => ref.read(authProvider.notifier).logout(),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _NavTile extends StatefulWidget {
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;
  const _NavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });
  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          transform: Matrix4.translationValues(_hover && !sel ? 4 : 0, 0, 0),
          decoration: BoxDecoration(
            gradient: sel
                ? LinearGradient(
                    colors: [
                      Colors.white.withOpacity(.18),
                      Colors.white.withOpacity(.08),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  )
                : _hover
                    ? LinearGradient(
                        colors: [
                          Colors.white.withOpacity(.08),
                          Colors.white.withOpacity(.03),
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      )
                    : null,
            color: sel || _hover ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border:
                sel ? Border.all(color: Colors.white.withOpacity(.14)) : null,
          ),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              width: 4,
              height: sel ? 24 : 0,
              decoration: BoxDecoration(
                color: AppColors.mint,
                borderRadius: BorderRadius.circular(4),
                boxShadow: sel
                    ? [
                        BoxShadow(
                          color: AppColors.mint.withOpacity(.7),
                          blurRadius: 10,
                        ),
                      ]
                    : null,
              ),
            ),
            SizedBox(width: sel ? 10 : 6),
            AnimatedScale(
              scale: sel || _hover ? 1.14 : 1,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: Icon(
                widget.item.icon,
                color: sel ? AppColors.mint : Colors.white70,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                widget.item.label,
                style: TextStyle(
                  color: sel ? Colors.white : Colors.white70,
                  fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 14,
                  letterSpacing: sel ? -0.1 : 0,
                ),
              ),
            ),
            if (sel)
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.mint.withOpacity(.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  final String title;
  final bool wide;
  final int unread;
  final M user;
  final VoidCallback onMenu;
  const _TopBar({
    required this.title,
    required this.wide,
    required this.unread,
    required this.user,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = isDark(context);
    return Container(
      height: 66,
      padding: EdgeInsets.symmetric(horizontal: wide ? 28 : 8),
      decoration: BoxDecoration(
        color: (dark ? const Color(0xFF111A1D) : Colors.white).withOpacity(.92),
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(children: [
        if (!wide)
          IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: onMenu,
          ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (w, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, .3),
                  end: Offset.zero,
                ).animate(a),
                child: w,
              ),
            ),
            child: Align(
              key: ValueKey(title),
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: dark ? 'Light mode' : 'Dark mode',
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (w, a) => RotationTransition(
              turns: Tween<double>(begin: .75, end: 1).animate(a),
              child: FadeTransition(opacity: a, child: w),
            ),
            child: Icon(
              dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              key: ValueKey(dark),
            ),
          ),
          onPressed: () => ref.read(themeModeProvider.notifier).state =
              dark ? ThemeMode.light : ThemeMode.dark,
        ),
        IconButton(
          tooltip: 'Notifications',
          icon: Badge(
            label: Text(
              '$unread',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
              ),
            ),
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.high,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(unread),
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 700),
              builder: (context, v, child) => Transform.rotate(
                angle: math.sin(v * math.pi * 5) * (1 - v) * .45,
                child: child,
              ),
              child: const Icon(Icons.notifications_rounded),
            ),
          ),
          onPressed: () => context.go('/notifications'),
        ),
        const SizedBox(width: 4),
        PopupMenuButton<String>(
          tooltip: 'Account',
          offset: const Offset(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    AppColors.mint.withOpacity(.7),
                    AppColors.teal.withOpacity(.7),
                  ],
                ),
              ),
              child: Avatar(
                url: user['profilePicture'],
                name: user['fullName'],
                radius: 17,
              ),
            ),
          ),
          onSelected: (v) => v == 'logout'
              ? ref.read(authProvider.notifier).logout()
              : context.go('/profile'),
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'profile',
              child: ListTile(
                leading: Icon(Icons.person_rounded, size: 20),
                title: Text('My profile'),
                dense: true,
              ),
            ),
            PopupMenuItem(
              value: 'logout',
              child: ListTile(
                leading: Icon(Icons.logout_rounded, size: 20),
                title: Text('Log out'),
                dense: true,
              ),
            ),
          ],
        ),
      ]),
    );
  }
}
