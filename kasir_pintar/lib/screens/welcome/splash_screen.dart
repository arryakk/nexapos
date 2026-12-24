import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/router/app_router.dart';
import '../../providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _loopCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  bool _minDelayDone = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _fadeAnim = CurvedAnimation(parent: _introCtrl, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.80, end: 1.0).animate(
      CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutBack),
    );
    _introCtrl.forward();

    _loopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();

    Future.delayed(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      _minDelayDone = true;
      _tryNavigate();
    });
  }

  void _tryNavigate() {
    if (_navigated || !_minDelayDone || !mounted) return;
    final auth = context.read<AuthProvider>();
    if (auth.isInitializing) return;

    _navigated = true;
    final target = auth.isAuthenticated
        ? AppRouter.homeRouteForRole(auth.profile!.role)
        : '/welcome';
    context.go(target);
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _loopCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isInitializing && _minDelayDone && !_navigated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryNavigate());
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              FadeTransition(
                opacity: _fadeAnim,
                child: ScaleTransition(
                  scale: _scaleAnim,
                  child: AnimatedBuilder(
                    animation: _loopCtrl,
                    builder: (context, child) {
                      final pulse = math.sin(_loopCtrl.value * 2 * math.pi);
                      final floatY = pulse * 4.0;
                      return Transform.translate(
                        offset: Offset(0, floatY),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Outer pulsing glow ring
                            Container(
                              width: 196 + (pulse * 8),
                              height: 196 + (pulse * 8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(0xFF2563EB)
                                        .withValues(alpha: 0.14),
                                    const Color(0xFF10B981)
                                        .withValues(alpha: 0.02),
                                  ],
                                ),
                              ),
                            ),
                            // Rotating loading arc around logo card
                            SizedBox(
                              width: 186,
                              height: 186,
                              child: CircularProgressIndicator(
                                strokeWidth: 3.5,
                                backgroundColor: const Color(0xFFE2E8F0)
                                    .withValues(alpha: 0.6),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF2563EB),
                                ),
                              ),
                            ),
                            child!,
                          ],
                        ),
                      );
                    },
                    child: Container(
                      width: 164,
                      height: 164,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF1E3A8A)
                                .withValues(alpha: 0.12),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/images/nexapos_logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30),
              FadeTransition(
                opacity: _fadeAnim,
                child: Column(
                  children: [
                    // Animated 3 bouncing dots
                    AnimatedBuilder(
                      animation: _loopCtrl,
                      builder: (context, _) {
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(3, (i) {
                            final phase =
                                (_loopCtrl.value - i * 0.18) % 1.0;
                            final bounce = math.sin(phase * 2 * math.pi);
                            final offsetY = bounce > 0 ? -bounce * 6 : 0.0;
                            return Transform.translate(
                              offset: Offset(0, offsetY),
                              child: Container(
                                width: 9,
                                height: 9,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i == 1
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF2563EB),
                                ),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Memuat ${AppConstants.appName}...',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              const Padding(
                padding: EdgeInsets.only(bottom: 20),
                child: Text(
                  'v${AppConstants.appVersion}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
