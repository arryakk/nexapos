import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../screens/admin/admin_dashboard_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/register_customer_screen.dart';
import '../../screens/auth/register_owner_screen.dart';
import '../../screens/cashier/pos_screen.dart';
import '../../screens/customer/customer_dashboard_screen.dart';
import '../../screens/driver/driver_dashboard_screen.dart';
import '../../screens/pj/pj_dashboard_screen.dart';
import '../../screens/welcome/splash_screen.dart';
import '../../screens/welcome/welcome_screen.dart';

class AppRouter {
  static CustomTransitionPage<void> _smoothPage(
    GoRouterState state,
    Widget child,
  ) {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  static GoRouter create(AuthProvider authProvider) {
    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: authProvider,
      redirect: (context, state) {
        final loc = state.matchedLocation;
        if (loc == '/splash') {
          return null;
        }
        if (authProvider.isInitializing || authProvider.isHoldingRedirect) {
          return null;
        }

        final isAuthRoute = loc == '/welcome' ||
            loc == '/login' ||
            loc == '/register-customer' ||
            loc == '/register-owner';

        if (!authProvider.isAuthenticated) {
          return isAuthRoute ? null : '/welcome';
        }

        final targetHome = homeRouteForRole(authProvider.profile!.role);
        if (isAuthRoute) {
          return targetHome;
        }

        // Strict role route guard
        if (!_isRouteAllowedForRole(loc, authProvider.profile!.role)) {
          return targetHome;
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/splash',
          pageBuilder: (_, state) => _smoothPage(state, const SplashScreen()),
        ),
        GoRoute(
          path: '/welcome',
          pageBuilder: (_, state) => _smoothPage(state, const WelcomeScreen()),
        ),
        GoRoute(
          path: '/login',
          pageBuilder: (_, state) => _smoothPage(state, const LoginScreen()),
        ),
        GoRoute(
          path: '/register-customer',
          pageBuilder: (_, state) =>
              _smoothPage(state, const RegisterCustomerScreen()),
        ),
        GoRoute(
          path: '/register-owner',
          pageBuilder: (_, state) =>
              _smoothPage(state, const RegisterOwnerScreen()),
        ),
        GoRoute(
          path: '/owner',
          pageBuilder: (_, state) =>
              _smoothPage(state, const AdminDashboardScreen()),
        ),
        GoRoute(
          path: '/admin',
          pageBuilder: (_, state) =>
              _smoothPage(state, const AdminDashboardScreen()),
        ),
        GoRoute(
          path: '/kasir',
          pageBuilder: (_, state) => _smoothPage(state, const PosScreen()),
        ),
        GoRoute(
          path: '/driver',
          pageBuilder: (_, state) =>
              _smoothPage(state, const DriverDashboardScreen()),
        ),
        GoRoute(
          path: '/pj',
          pageBuilder: (_, state) =>
              _smoothPage(state, const PjDashboardScreen()),
        ),
        GoRoute(
          path: '/customer',
          pageBuilder: (_, state) =>
              _smoothPage(state, const CustomerDashboardScreen()),
        ),
      ],
    );
  }

  static String homeRouteForRole(String role) {
    return switch (role) {
      AppConstants.roleOwner => '/owner',
      AppConstants.roleAdmin => '/admin',
      AppConstants.roleKasir => '/kasir',
      AppConstants.roleDriver => '/driver',
      AppConstants.rolePj => '/pj',
      _ => '/customer',
    };
  }

  static bool _isRouteAllowedForRole(String route, String role) {
    if (role == AppConstants.roleOwner) {
      return route == '/owner' || route == '/admin' || route == '/kasir';
    }
    if (role == AppConstants.roleAdmin) {
      return route == '/admin' || route == '/kasir';
    }
    return route == homeRouteForRole(role);
  }
}
