import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/helpers.dart';
import '../../core/theme.dart';
import '../../shared/widgets.dart';

class AuthScaffold extends StatelessWidget {
  final Widget child;
  const AuthScaffold({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SizedBox.expand(
          child: AnimatedGradientBox(
            colors: const [
              Color(0xFF062F3A),
              Color(0xFF0A4F5C),
              Color(0xFF0E7C86),
              Color(0xFF14B8A6)
            ],
            child: Stack(children: [
              const Positioned.fill(child: FloatingShapes(count: 8)),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-.7, -.5),
                        radius: 1.4,
                        colors: [
                          Colors.white.withOpacity(.07),
                          Colors.transparent
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              LayoutBuilder(builder: (c, box) {
                final wide = box.maxWidth >= 950 && box.maxHeight >= 560;
                return Row(children: [
                  if (wide) const Expanded(flex: 5, child: _BrandPanel()),
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Column(children: [
                            if (!wide) ...[
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.white.withOpacity(.14),
                                      Colors.white.withOpacity(.04)
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white24),
                                  boxShadow: [
                                    BoxShadow(
                                        color: Colors.black.withOpacity(.2),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6))
                                  ],
                                ),
                                child: const BrandMark(size: 34),
                              ),
                              const SizedBox(height: 14),
                              ShaderMask(
                                shaderCallback: (bounds) => LinearGradient(
                                  colors: [
                                    Colors.white,
                                    AppColors.mint,
                                    Colors.white
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ).createShader(bounds),
                                blendMode: BlendMode.srcIn,
                                child: const Text('DermAI',
                                    style: TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1.0)),
                              ),
                              const SizedBox(height: 4),
                              Text('AI-assisted dermatology',
                                  style: TextStyle(
                                      color: Colors.white.withOpacity(.7),
                                      fontSize: 13,
                                      letterSpacing: 0.3)),
                              const SizedBox(height: 22),
                            ],
                            FadeSlideIn(
                                from: const Offset(0, .05), child: child),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]);
              }),
            ]),
          ),
        ),
      );
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  static const _features = [
    (
      Icons.psychology_alt_rounded,
      'Explainable AI',
      'Grad-CAM heatmaps show what the model looked at.'
    ),
    (
      Icons.medical_services_rounded,
      'Certified dermatologists',
      'Book appointments and get doctor-approved advice.'
    ),
    (
      Icons.forum_rounded,
      'Real-time care',
      'Secure chat, notifications and digital prescriptions.'
    ),
    (
      Icons.lock_rounded,
      'Private & auditable',
      'Role-based access and a full audit trail.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight;
      final tiny = h < 520;
      final short = h < 680;

      return ClipRect(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: h),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tiny ? 32 : 56,
                vertical: tiny ? 24 : 48,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const FadeSlideIn(child: _BrandHeader()),
                  SizedBox(height: tiny ? 8 : 14),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 200),
                    child: const _Tagline(),
                  ),
                  if (!tiny) ...[
                    SizedBox(height: short ? 16 : 28),
                    SizedBox(
                      height: short ? 60 : 90,
                      child: const EcgLine(color: AppColors.mint),
                    ),
                  ],
                  SizedBox(height: short ? 16 : 28),
                  for (int i = 0; i < _features.length; i++)
                    _FeatureTile(
                      icon: _features[i].$1,
                      title: _features[i].$2,
                      subtitle: _features[i].$3,
                      index: i,
                      compact: tiny,
                    ),
                  if (!short) ...[
                    const SizedBox(height: 22),
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 1000),
                      child: _TrustRow(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      const BrandMark(size: 36),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Colors.white, AppColors.mint, Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ).createShader(bounds),
              blendMode: BlendMode.srcIn,
              child: const Text(
                'DermAI',
                style: TextStyle(
                  fontSize: 46,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const _VerifiedPill(),
          ],
        ),
      ),
    ]);
  }
}

class _VerifiedPill extends StatelessWidget {
  const _VerifiedPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          AppColors.mint.withOpacity(.22),
          AppColors.mint.withOpacity(.06),
        ]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.mint.withOpacity(.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.verified_rounded, size: 12, color: AppColors.mint),
        const SizedBox(width: 5),
        const Text(
          'Clinically verified',
          style: TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ]),
    );
  }
}

class _Tagline extends StatelessWidget {
  const _Tagline();

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: Colors.white.withOpacity(.9),
          fontSize: 17,
          height: 1.5,
          fontWeight: FontWeight.w500,
        ),
        children: [
          const TextSpan(text: 'AI assists doctors; '),
          TextSpan(
            text: 'doctors make the final decision.',
            style: TextStyle(
              color: AppColors.mint,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final int index;
  final bool compact;

  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.index,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: 450 + index * 150),
      from: const Offset(-.08, 0),
      child: Padding(
        padding: EdgeInsets.only(bottom: compact ? 10 : 16),
        child: Row(children: [
          Container(
            width: compact ? 38 : 46,
            height: compact ? 38 : 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.white.withOpacity(.22),
                  Colors.white.withOpacity(.06)
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(.18),
                    blurRadius: 12,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Icon(icon, color: Colors.white, size: compact ? 18 : 22),
          ),
          SizedBox(width: compact ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 14 : 15.5,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withOpacity(.78),
                    fontSize: compact ? 12 : 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(.1),
            Colors.white.withOpacity(.04),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(.14)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _Stat(
              icon: Icons.medical_information_rounded,
              value: '10K+',
              label: 'Scans'),
          _StatDivider(),
          _Stat(
              icon: Icons.medical_services_rounded,
              value: '500+',
              label: 'Doctors'),
          _StatDivider(),
          _Stat(icon: Icons.star_rounded, value: '99%', label: 'Satisfaction'),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _Stat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: AppColors.mint, size: 16),
      const SizedBox(height: 5),
      Text(value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          )),
      const SizedBox(height: 1),
      Text(label,
          style: TextStyle(
            color: Colors.white.withOpacity(.65),
            fontSize: 10,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
          )),
    ]);
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      color: Colors.white.withOpacity(.14),
    );
  }
}

String? vReq(String? v, [String name = 'This field']) =>
    (v == null || v.trim().isEmpty) ? '$name is required' : null;
String? vEmail(String? v) =>
    (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
        ? 'Enter a valid email'
        : null;
String? vPass(String? v) {
  if (v == null || v.length < 8) return 'At least 8 characters';
  if (!RegExp(r'[A-Z]').hasMatch(v) ||
      !RegExp(r'[a-z]').hasMatch(v) ||
      !RegExp(r'[0-9]').hasMatch(v))
    return 'Use upper, lower case and a number';
  return null;
}

class _GradientButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;
  const _GradientButton(
      {required this.label,
      required this.icon,
      this.onPressed,
      this.busy = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: busy ? null : AppColors.gradient,
          color: busy ? Theme.of(context).disabledColor : null,
          borderRadius: BorderRadius.circular(12),
          boxShadow: busy
              ? null
              : [
                  BoxShadow(
                      color: AppColors.teal.withOpacity(.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6))
                ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: busy ? null : onPressed,
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              letterSpacing: 0.2)),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final bool topMargin;
  const _ErrorBanner(this.message, {this.topMargin = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: topMargin
          ? const EdgeInsets.only(top: 12)
          : const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.withOpacity(.25)),
      ),
      child: Row(children: [
        Icon(Icons.error_outline_rounded, size: 18, color: Colors.red.shade700),
        const SizedBox(width: 8),
        Expanded(
            child: Text(message,
                style: TextStyle(
                    color: Colors.red.shade700, fontSize: 13, height: 1.4))),
      ]),
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  final String message;
  const _SuccessBanner(this.message);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          AppColors.low.withOpacity(.12),
          AppColors.mint.withOpacity(.04)
        ]),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.low.withOpacity(.25)),
      ),
      child: Row(children: [
        Icon(Icons.check_circle_outline_rounded,
            size: 18, color: AppColors.low),
        const SizedBox(width: 8),
        Expanded(
            child: Text(message,
                style: TextStyle(
                    color: AppColors.low,
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _pass = TextEditingController();
  final _emailFocus = FocusNode(), _passFocus = FocusNode();
  bool _busy = false, _hide = true, _remember = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _emailFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final err =
        await ref.read(authProvider.notifier).login(_email.text, _pass.text);
    if (mounted)
      setState(() {
        _busy = false;
        _error = err;
      });
  }

  void _comingSoon(String feature) {
    snack(context, '$feature is coming soon.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = theme.hintColor;
    final isMobile = MediaQuery.of(context).size.width < 950;

    return AuthScaffold(
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(28, 26, 28, 22),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.teal.withOpacity(.22),
                        AppColors.mint.withOpacity(.06),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.teal.withOpacity(.18)),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.teal.withOpacity(.15),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.health_and_safety_rounded,
                      color: AppColors.teal, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your skin health, one tap away',
                        style: TextStyle(
                            color: hint,
                            fontSize: 13,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 22),
              TextFormField(
                controller: _email,
                focusNode: _emailFocus,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                onFieldSubmitted: (_) => _passFocus.requestFocus(),
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: vEmail,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _pass,
                focusNode: _passFocus,
                obscureText: _hide,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        _hide
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        key: ValueKey(_hide),
                      ),
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) => vReq(v, 'Password'),
              ),
              const SizedBox(height: 4),
              Row(children: [
                SizedBox(
                  height: 32,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _remember,
                        onChanged: (v) =>
                            setState(() => _remember = v ?? false),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      GestureDetector(
                        onTap: () => setState(() => _remember = !_remember),
                        child: Text(
                          'Remember me',
                          style: TextStyle(fontSize: 12.5, color: hint),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => context.go('/forgot'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Forgot password?'),
                ),
              ]),
              const SizedBox(height: 10),
              if (_error != null) _ErrorBanner(_error!),
              _GradientButton(
                label: 'Sign in',
                icon: Icons.login_rounded,
                busy: _busy,
                onPressed: _submit,
              ),
              if (isMobile) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => _comingSoon('Biometric sign-in'),
                    icon: const Icon(Icons.fingerprint, size: 22),
                    label: const Text('Sign in with biometrics'),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: Divider(color: theme.dividerColor)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Or continue with',
                    style: TextStyle(color: hint, fontSize: 11.5),
                  ),
                ),
                Expanded(child: Divider(color: theme.dividerColor)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _comingSoon('Google sign-in'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.g_mobiledata,
                            size: 26, color: theme.colorScheme.onSurface),
                        const SizedBox(width: 4),
                        Text(
                          'Google',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _comingSoon('Apple sign-in'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.apple,
                            size: 22, color: theme.colorScheme.onSurface),
                        const SizedBox(width: 6),
                        Text(
                          'Apple',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface),
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    AppColors.low.withOpacity(.09),
                    AppColors.mint.withOpacity(.04),
                  ]),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.low.withOpacity(.18)),
                ),
                child: Row(children: [
                  Icon(Icons.verified_user_rounded,
                      size: 15, color: AppColors.low),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'End-to-end encrypted • HIPAA-ready',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.low,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Divider(color: theme.dividerColor)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'New to DermAI?',
                    style: TextStyle(color: hint, fontSize: 12.5),
                  ),
                ),
                Expanded(child: Divider(color: theme.dividerColor)),
              ]),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => context.go('/register'),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Create a free account'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final c = {
    for (final k in [
      'name',
      'email',
      'phone',
      'pass',
      'license',
      'qual',
      'exp',
      'spec'
    ])
      k: TextEditingController()
  };
  String role = 'patient', gender = 'male';
  DateTime? dob;
  XFile? pic;
  List<int>? picBytes;
  bool busy = false, hide = true;
  String? error;

  Future<void> _pick() async {
    final f = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 800);
    if (f != null) {
      final b = await f.readAsBytes();
      setState(() {
        pic = f;
        picBytes = b;
      });
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (dob == null) {
      setState(() => error = 'Please select your date of birth');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final fd = FormData.fromMap({
      'fullName': c['name']!.text.trim(),
      'email': c['email']!.text.trim(),
      'phone': c['phone']!.text.trim(),
      'password': c['pass']!.text,
      'gender': gender,
      'dateOfBirth': dob!.toIso8601String(),
      'role': role,
      if (role == 'doctor') ...{
        'licenseNumber': c['license']!.text.trim(),
        'qualification': c['qual']!.text.trim(),
        'experienceYears': c['exp']!.text.trim(),
        'specialization': c['spec']!.text.trim(),
      },
      if (picBytes != null)
        'profilePicture':
            MultipartFile.fromBytes(picBytes!, filename: pic!.name),
    });
    final r = await ref.read(authProvider.notifier).register(fd);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = r.error;
    });
    if (r.info != null) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          icon: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 800),
            curve: Curves.elasticOut,
            builder: (context, v, w) => Transform.scale(scale: v, child: w),
            child: const Icon(Icons.verified_user_rounded,
                size: 48, color: AppColors.low),
          ),
          title: const Text('Registration received'),
          content: Text(r.info!),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'))
          ],
        ),
      );
      if (mounted) context.go('/login');
    }
  }

  Widget _f(String key, String label, IconData icon,
          {bool pass = false,
          TextInputType? type,
          String? Function(String?)? v}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c[key],
          obscureText: pass && hide,
          keyboardType: type,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon),
            helperText:
                pass ? 'Min 8 chars with upper, lower case and a number' : null,
            suffixIcon: pass
                ? IconButton(
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                          hide
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          key: ValueKey(hide)),
                    ),
                    onPressed: () => setState(() => hide = !hide),
                  )
                : null,
          ),
          validator: v ?? (x) => vReq(x, label),
        ),
      );

  @override
  Widget build(BuildContext context) => AuthScaffold(
        child: AppCard(
          padding: const EdgeInsets.all(28),
          child: Form(
            key: _form,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Create your account',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              const SizedBox(height: 4),
              Text('Join DermAI in a few steps',
                  style: TextStyle(
                      color: Theme.of(context).hintColor, fontSize: 13)),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: 'patient',
                        label: Text('Patient'),
                        icon: Icon(Icons.person_rounded)),
                    ButtonSegment(
                        value: 'doctor',
                        label: Text('Dermatologist'),
                        icon: Icon(Icons.medical_services_rounded)),
                  ],
                  selected: {role},
                  onSelectionChanged: (s) => setState(() => role = s.first),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Stack(children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [
                        AppColors.teal.withOpacity(.3),
                        AppColors.mint.withOpacity(.1)
                      ]),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.teal.withOpacity(.25),
                            blurRadius: 20)
                      ],
                    ),
                    padding: const EdgeInsets.all(3),
                    child: GestureDetector(
                      onTap: _pick,
                      child: CircleAvatar(
                        radius: 44,
                        backgroundColor: AppColors.teal.withOpacity(.12),
                        backgroundImage: picBytes != null
                            ? MemoryImage(Uint8List.fromList(picBytes!))
                            : null,
                        child: picBytes == null
                            ? const Icon(Icons.person_rounded,
                                size: 40, color: AppColors.teal)
                            : null,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: GestureDetector(
                      onTap: _pick,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          gradient: AppColors.gradient,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Theme.of(context).cardColor, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                                color: AppColors.teal.withOpacity(.4),
                                blurRadius: 8)
                          ],
                        ),
                        child: const Icon(Icons.camera_alt_rounded,
                            size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
              _f('name', 'Full name', Icons.badge_outlined,
                  v: (x) => (x == null || x.trim().length < 3)
                      ? 'Enter your full name'
                      : null),
              _f('email', 'Email', Icons.mail_outline,
                  type: TextInputType.emailAddress, v: vEmail),
              _f('phone', 'Phone', Icons.phone_outlined,
                  type: TextInputType.phone,
                  v: (x) => RegExp(r'^[0-9+\-\s]{7,16}$').hasMatch(x ?? '')
                      ? null
                      : 'Enter a valid phone number'),
              _f('pass', 'Password', Icons.lock_outline, pass: true, v: vPass),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'Gender'),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('Male')),
                      DropdownMenuItem(value: 'female', child: Text('Female')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (v) => setState(() => gender = v!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: DateTime(2000),
                        firstDate: DateTime(1920),
                        lastDate: DateTime.now(),
                      );
                      if (d != null) setState(() => dob = d);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                          labelText: 'Date of birth',
                          prefixIcon: Icon(Icons.cake_outlined)),
                      child: Text(dob == null
                          ? 'Select'
                          : DateFormat('d MMM y').format(dob!)),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              if (role == 'doctor') ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      AppColors.medium.withOpacity(.15),
                      AppColors.medium.withOpacity(.05)
                    ]),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: AppColors.medium.withOpacity(.25)),
                  ),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 18, color: AppColors.medium),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                              'Doctor accounts must be approved by an administrator before you can log in.',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  fontWeight: FontWeight.w500)),
                        ),
                      ]),
                ),
                _f('license', 'Medical license number',
                    Icons.verified_outlined),
                _f('qual', 'Qualification (e.g. MBBS, FCPS Dermatology)',
                    Icons.school_outlined),
                _f('exp', 'Years of experience', Icons.work_outline,
                    type: TextInputType.number,
                    v: (x) => int.tryParse(x ?? '') == null
                        ? 'Enter a number'
                        : null),
                _f('spec', 'Specialization', Icons.local_hospital_outlined),
              ],
              if (error != null) _ErrorBanner(error!),
              _GradientButton(
                  label: 'Create account',
                  icon: Icons.check_rounded,
                  busy: busy,
                  onPressed: _submit),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Already registered?'),
                TextButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Sign in')),
              ]),
            ]),
          ),
        ),
      );
}

class ForgotScreen extends ConsumerStatefulWidget {
  const ForgotScreen({super.key});
  @override
  ConsumerState<ForgotScreen> createState() => _ForgotState();
}

class _ForgotState extends ConsumerState<ForgotScreen> {
  final _email = TextEditingController(),
      _token = TextEditingController(),
      _pass = TextEditingController();
  bool step2 = false, busy = false;
  String? msg, error;

  Future<void> _send() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final r = await ref.dio
          .post('/auth/forgot-password', data: {'email': _email.text.trim()});
      if (r.data['devResetToken'] != null)
        _token.text = r.data['devResetToken'];
      setState(() {
        step2 = true;
        msg = r.data['message'];
      });
    } catch (e) {
      setState(() => error = errMsg(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _reset() async {
    final pe = vPass(_pass.text);
    if (pe != null) {
      setState(() => error = pe);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.dio.post('/auth/reset-password',
          data: {'token': _token.text.trim(), 'password': _pass.text});
      if (mounted) {
        snack(context, 'Password updated. Please sign in.');
        context.go('/login');
      }
    } catch (e) {
      setState(() => error = errMsg(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        child: AppCard(
          padding: const EdgeInsets.all(28),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    AppColors.teal.withOpacity(.18),
                    AppColors.teal.withOpacity(.06)
                  ]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                    step2
                        ? Icons.lock_reset_rounded
                        : Icons.lock_outline_rounded,
                    color: AppColors.teal,
                    size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(step2 ? 'Reset password' : 'Forgot password?',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5)),
                      Text(
                          step2
                              ? 'Enter the token and choose a new password'
                              : 'We will send you a reset token',
                          style: TextStyle(
                              color: Theme.of(context).hintColor,
                              fontSize: 13)),
                    ]),
              ),
            ]),
            const SizedBox(height: 20),
            if (step2 && msg != null) _SuccessBanner(msg!),
            if (!step2)
              TextField(
                  controller: _email,
                  decoration: const InputDecoration(
                      labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)))
            else ...[
              TextField(
                  controller: _token,
                  decoration: const InputDecoration(
                      labelText: 'Reset token',
                      prefixIcon: Icon(Icons.key_rounded))),
              const SizedBox(height: 14),
              TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'New password',
                      prefixIcon: Icon(Icons.lock_outline))),
            ],
            if (error != null) _ErrorBanner(error!, topMargin: true),
            const SizedBox(height: 20),
            _GradientButton(
              label: step2 ? 'Update password' : 'Send reset token',
              icon: step2 ? Icons.check_rounded : Icons.send_rounded,
              busy: busy,
              onPressed: step2 ? _reset : _send,
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => context.go('/login'),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Back to sign in'),
            ),
          ]),
        ),
      );
}
