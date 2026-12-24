import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/modern_navigation.dart';

enum _LoginFeedbackPhase { idle, loading, success, error }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  late final AnimationController _shakeCtrl;
  AuthProvider? _authRef;
  bool _obscurePassword = true;
  _LoginFeedbackPhase _phase = _LoginFeedbackPhase.idle;
  String? _inlineError;
  String? _successUserName;
  String? _successRole;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _authRef = context.read<AuthProvider>();
  }

  @override
  void dispose() {
    _authRef?.releaseRedirect();
    _shakeCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_phase == _LoginFeedbackPhase.loading ||
        _phase == _LoginFeedbackPhase.success) {
      return;
    }
    if (!_formKey.currentState!.validate()) {
      _shakeCtrl.forward(from: 0);
      return;
    }

    FocusScope.of(context).unfocus();
    final auth = context.read<AuthProvider>();
    setState(() {
      _inlineError = null;
      _phase = _LoginFeedbackPhase.loading;
    });

    final ok = await auth.signIn(
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
      holdRedirect: true,
    );
    if (!mounted) return;

    if (ok) {
      setState(() {
        _successUserName = auth.profile?.fullName ?? 'Pengguna';
        _successRole = auth.profile?.role ?? '';
        _phase = _LoginFeedbackPhase.success;
      });
      await Future<void>.delayed(const Duration(milliseconds: 950));
      if (mounted) {
        auth.releaseRedirect();
      }
      return;
    }

    final errMsg =
        auth.errorMessage ?? 'Email atau kata sandi salah. Silakan coba lagi.';
    setState(() {
      _inlineError = errMsg;
      _phase = _LoginFeedbackPhase.error;
    });
    _shakeCtrl.forward(from: 0);
  }

  void _dismissErrorOverlay() {
    if (_phase != _LoginFeedbackPhase.error) return;
    setState(() => _phase = _LoginFeedbackPhase.idle);
  }

  Future<void> _showResetPasswordDialog() async {
    final resetCtrl = TextEditingController(text: _emailCtrl.text);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Kata Sandi'),
        content: TextField(
          controller: resetCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email Terdaftar',
            hintText: 'nama@email.com',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kirim Link Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final email = resetCtrl.text.trim();
      if (email.isEmpty || !email.contains('@')) return;
      final auth = context.read<AuthProvider>();
      final ok = await auth.resetPassword(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Link reset kata sandi telah dikirim ke $email'
                : (auth.errorMessage ?? 'Gagal mengirim email reset'),
          ),
        ),
      );
    }
    resetCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isBusy = _phase == _LoginFeedbackPhase.loading ||
        _phase == _LoginFeedbackPhase.success ||
        auth.isLoading;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE0ECFF),
                  Color(0xFFF8FAFC),
                  Color(0xFFD1FAE5),
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        Material(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: isBusy
                                ? null
                                : () {
                                    if (context.canPop()) {
                                      context.pop();
                                    } else {
                                      context.go('/welcome');
                                    }
                                  },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    size: 16,
                                    color: Color(0xFF0F172A),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Kembali',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/images/nexapos_icon.png',
                                width: 18,
                                height: 18,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                AppConstants.appName,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Main Centered Login Card
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        child: AnimatedEntrance(
                          duration: const Duration(milliseconds: 380),
                          offsetY: 16,
                          child: AnimatedBuilder(
                            animation: _shakeCtrl,
                            builder: (context, child) {
                              final shakeOffset =
                                  math.sin(_shakeCtrl.value * math.pi * 4) *
                                      (1 - _shakeCtrl.value) *
                                      8;
                              return Transform.translate(
                                offset: Offset(shakeOffset, 0),
                                child: child,
                              );
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 430),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF1E3A8A)
                                          .withValues(alpha: 0.08),
                                      blurRadius: 32,
                                      offset: const Offset(0, 14),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(26),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Center(
                                          child: Container(
                                            width: 68,
                                            height: 68,
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color: const Color(0xFFE2E8F0),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF2563EB)
                                                      .withValues(alpha: 0.14),
                                                  blurRadius: 16,
                                                  offset: const Offset(0, 6),
                                                ),
                                              ],
                                            ),
                                            child: Image.asset(
                                              'assets/images/nexapos_icon.png',
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        const Text(
                                          'Masuk ke ${AppConstants.appName}',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.4,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          'Masuk dengan akun Owner, Staff, atau Pelanggan Anda',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Color(0xFF64748B),
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 20),

                                        // Inline animated error alert
                                        AnimatedSize(
                                          duration:
                                              const Duration(milliseconds: 220),
                                          curve: Curves.easeOutCubic,
                                          child: _inlineError != null
                                              ? Container(
                                                  margin: const EdgeInsets.only(
                                                      bottom: 16),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 12,
                                                    vertical: 10,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFFEF2F2),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                    border: Border.all(
                                                      color: const Color(
                                                          0xFFFECACA),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      const Icon(
                                                        Icons
                                                            .error_outline_rounded,
                                                        color:
                                                            Color(0xFFDC2626),
                                                        size: 20,
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Text(
                                                          _inlineError!,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12.5,
                                                            color: Color(
                                                                0xFF991B1B),
                                                            fontWeight:
                                                                FontWeight.w500,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                              : const SizedBox.shrink(),
                                        ),

                                        TextFormField(
                                          controller: _emailCtrl,
                                          enabled: !isBusy,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [
                                            AutofillHints.email,
                                          ],
                                          onChanged: (_) {
                                            if (_inlineError != null) {
                                              setState(
                                                  () => _inlineError = null);
                                            }
                                          },
                                          decoration: const InputDecoration(
                                            labelText: 'Email',
                                            hintText: 'nama@email.com',
                                            prefixIcon:
                                                Icon(Icons.email_outlined),
                                          ),
                                          validator: (v) {
                                            if (v == null ||
                                                !v.trim().contains('@')) {
                                              return 'Masukkan alamat email yang valid';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 14),
                                        TextFormField(
                                          controller: _passwordCtrl,
                                          enabled: !isBusy,
                                          obscureText: _obscurePassword,
                                          textInputAction: TextInputAction.done,
                                          autofillHints: const [
                                            AutofillHints.password,
                                          ],
                                          onChanged: (_) {
                                            if (_inlineError != null) {
                                              setState(
                                                  () => _inlineError = null);
                                            }
                                          },
                                          decoration: InputDecoration(
                                            labelText: 'Kata Sandi',
                                            hintText: 'Minimal 6 karakter',
                                            prefixIcon:
                                                const Icon(Icons.lock_outline),
                                            suffixIcon: IconButton(
                                              icon: Icon(
                                                _obscurePassword
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                        .visibility_off_outlined,
                                              ),
                                              onPressed: () => setState(
                                                () => _obscurePassword =
                                                    !_obscurePassword,
                                              ),
                                            ),
                                          ),
                                          validator: (v) {
                                            if (v == null || v.length < 6) {
                                              return 'Kata sandi minimal 6 karakter';
                                            }
                                            return null;
                                          },
                                          onFieldSubmitted: (_) => _submit(),
                                        ),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: isBusy
                                                ? null
                                                : _showResetPasswordDialog,
                                            child:
                                                const Text('Lupa Kata Sandi?'),
                                          ),
                                        ),
                                        const SizedBox(height: 6),

                                        // Gradient Submit Button
                                        Material(
                                          color: Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            onTap: isBusy ? null : _submit,
                                            child: Ink(
                                              height: 50,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: isBusy
                                                      ? const [
                                                          Color(0xFF93C5FD),
                                                          Color(0xFF818CF8),
                                                        ]
                                                      : const [
                                                          Color(0xFF2563EB),
                                                          Color(0xFF1D4ED8),
                                                        ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color:
                                                        const Color(0xFF2563EB)
                                                            .withValues(
                                                                alpha: 0.28),
                                                    blurRadius: 12,
                                                    offset: const Offset(0, 5),
                                                  ),
                                                ],
                                              ),
                                              child: Center(
                                                child: isBusy
                                                    ? const SizedBox(
                                                        width: 22,
                                                        height: 22,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2.4,
                                                          color: Colors.white,
                                                        ),
                                                      )
                                                    : const Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            Icons.login_rounded,
                                                            color: Colors.white,
                                                            size: 19,
                                                          ),
                                                          SizedBox(width: 8),
                                                          Text(
                                                            'Masuk Sekarang',
                                                            style: TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        const Divider(
                                          height: 1,
                                          color: Color(0xFFE2E8F0),
                                        ),
                                        const SizedBox(height: 14),
                                        Wrap(
                                          alignment: WrapAlignment.center,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 4,
                                          children: [
                                            const Text(
                                              'Pelanggan baru?',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                ),
                                                minimumSize: Size.zero,
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                              ),
                                              onPressed: isBusy
                                                  ? null
                                                  : () => context
                                                      .go('/register-customer'),
                                              child: const Text(
                                                'Daftar Akun',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const Text(
                                              '•',
                                              style: TextStyle(
                                                color: Color(0xFFCBD5E1),
                                              ),
                                            ),
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                ),
                                                minimumSize: Size.zero,
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                              ),
                                              onPressed: isBusy
                                                  ? null
                                                  : () => context
                                                      .go('/register-owner'),
                                              child: const Text(
                                                'Buat Toko',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF059669),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Animated Loading / Success / Error Modal Overlay
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _phase == _LoginFeedbackPhase.idle
                ? const SizedBox.shrink(key: ValueKey('overlay-idle'))
                : Container(
                    key: const ValueKey('overlay-active'),
                    color: const Color(0xFF0F172A).withValues(alpha: 0.45),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Material(
                        color: Colors.white,
                        elevation: 16,
                        shadowColor: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(26),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 28,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            switchInCurve: Curves.easeOutBack,
                            transitionBuilder: (child, anim) => ScaleTransition(
                              scale: Tween<double>(begin: 0.9, end: 1.0)
                                  .animate(anim),
                              child: FadeTransition(opacity: anim, child: child),
                            ),
                            child: switch (_phase) {
                              _LoginFeedbackPhase.loading =>
                                const _LoginLoadingStatusView(
                                  key: ValueKey('status-loading'),
                                ),
                              _LoginFeedbackPhase.success =>
                                _LoginSuccessStatusView(
                                  key: const ValueKey('status-success'),
                                  userName: _successUserName ?? 'Pengguna',
                                  role: _successRole ?? '',
                                ),
                              _LoginFeedbackPhase.error =>
                                _LoginErrorStatusView(
                                  key: const ValueKey('status-error'),
                                  message: _inlineError ??
                                      'Gagal login. Periksa kembali akun Anda.',
                                  onRetry: _dismissErrorOverlay,
                                ),
                              _LoginFeedbackPhase.idle =>
                                const SizedBox.shrink(),
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LoginLoadingStatusView extends StatefulWidget {
  const _LoginLoadingStatusView({super.key});

  @override
  State<_LoginLoadingStatusView> createState() =>
      _LoginLoadingStatusViewState();
}

class _LoginLoadingStatusViewState extends State<_LoginLoadingStatusView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _pulseCtrl,
          builder: (context, child) {
            final scale = 0.94 + (_pulseCtrl.value * 0.12);
            return Transform.scale(
              scale: scale,
              child: Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFDBEAFE),
                      const Color(0xFFBFDBFE).withValues(alpha: 0.7),
                    ],
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: const CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: Color(0xFF2563EB),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'Memverifikasi Akun...',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Menghubungkan ke server ${AppConstants.appName}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

class _LoginSuccessStatusView extends StatelessWidget {
  final String userName;
  final String role;

  const _LoginSuccessStatusView({
    super.key,
    required this.userName,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1.0),
          duration: const Duration(milliseconds: 420),
          curve: Curves.elasticOut,
          builder: (context, scale, child) {
            return Transform.scale(scale: scale, child: child);
          },
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF10B981), Color(0xFF059669)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF059669).withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 42,
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Login Berhasil!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF059669),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Selamat datang, $userName',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
        if (role.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Text(
              role.toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF059669),
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        const Text(
          'Mengarahkan ke dashboard...',
          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
      ],
    );
  }
}

class _LoginErrorStatusView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoginErrorStatusView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1.0),
          duration: const Duration(milliseconds: 380),
          curve: Curves.elasticOut,
          builder: (context, scale, child) {
            return Transform.scale(scale: scale, child: child);
          },
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF87171), Color(0xFFDC2626)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFDC2626).withValues(alpha: 0.32),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.close_rounded,
              color: Colors.white,
              size: 42,
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Login Gagal',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFFDC2626),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF475569),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: onRetry,
            child: const Text('Coba Lagi'),
          ),
        ),
      ],
    );
  }
}
