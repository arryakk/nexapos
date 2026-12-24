import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/modern_navigation.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final configured = auth.isSupabaseConfigured;

    return Scaffold(
      body: Container(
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
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: AnimatedEntrance(
                duration: const Duration(milliseconds: 420),
                offsetY: 18,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.08),
                        blurRadius: 32,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2563EB)
                                    .withValues(alpha: 0.14),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/images/nexapos_icon.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'NexaPos',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Solusi Kasir Digital, Stok, Keuangan & Chat Pelanggan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF64748B),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (!configured)
                          Container(
                            padding: const EdgeInsets.all(14),
                            margin: const EdgeInsets.only(bottom: 20),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.amber.shade300),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: Colors.amber.shade900,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Koneksi server aplikasi belum siap. Periksa pengaturan koneksi terlebih dahulu.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        _ActionTileButton(
                          icon: Icons.login_rounded,
                          title: 'Masuk Akun',
                          subtitle: 'Owner, Admin, Kasir, Driver, PJ & Pelanggan',
                          gradient: const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                          foregroundColor: Colors.white,
                          onTap: configured ? () => context.push('/login') : null,
                        ),
                        const SizedBox(height: 12),
                        _ActionTileButton(
                          icon: Icons.add_business_rounded,
                          title: 'Daftar Toko Baru',
                          subtitle: 'Buat toko dan akun Pemilik (Owner)',
                          backgroundColor: const Color(0xFFF0FDF4),
                          borderColor: const Color(0xFFBBF7D0),
                          iconBgColor: const Color(0xFF059669),
                          foregroundColor: const Color(0xFF065F46),
                          onTap: configured
                              ? () => context.push('/register-owner')
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _ActionTileButton(
                          icon: Icons.person_add_alt_1_rounded,
                          title: 'Daftar Pelanggan',
                          subtitle: 'Lihat katalog toko & chat langsung dengan kasir',
                          backgroundColor: const Color(0xFFF8FAFC),
                          borderColor: const Color(0xFFE2E8F0),
                          iconBgColor: const Color(0xFF475569),
                          foregroundColor: const Color(0xFF1E293B),
                          onTap: configured
                              ? () => context.push('/register-customer')
                              : null,
                        ),
                        const SizedBox(height: 22),
                        const Divider(height: 1, color: Color(0xFFE2E8F0)),
                        const SizedBox(height: 12),
                        Text(
                          'Developed by Tim ${AppConstants.developerCohort}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${AppConstants.developerProgram} • v${AppConstants.appVersion}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFF94A3B8),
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
        ),
      ),
    );
  }
}

class _ActionTileButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color>? gradient;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? iconBgColor;
  final Color foregroundColor;
  final VoidCallback? onTap;

  const _ActionTileButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.gradient,
    this.backgroundColor,
    this.borderColor,
    this.iconBgColor,
    required this.foregroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPrimary = gradient != null;
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: gradient != null
                  ? LinearGradient(colors: gradient!)
                  : null,
              color: backgroundColor,
              borderRadius: BorderRadius.circular(18),
              border: borderColor != null ? Border.all(color: borderColor!) : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isPrimary
                        ? Colors.white.withValues(alpha: 0.2)
                        : iconBgColor,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: foregroundColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isPrimary
                              ? Colors.white.withValues(alpha: 0.85)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: isPrimary
                      ? Colors.white.withValues(alpha: 0.85)
                      : const Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
