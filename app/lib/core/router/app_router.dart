import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/providers/app_providers.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/more/kyc_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/more/notifications_screen.dart';
import '../../features/more/profile_settings_screen.dart';
import '../../features/more/reminders_screen.dart';
import '../../features/more/support_screen.dart';
import '../../features/pay/billers_screen.dart';
import '../../features/pay/pay_provider_screen.dart';
import '../../features/pay/pay_screen.dart';
import '../../features/public/company_pages_screen.dart';
import '../../features/public/offers_screen.dart';
import '../../features/public/services_screen.dart';
import '../../features/rewards/referral_screen.dart';
import '../../features/rewards/rewards_screen.dart';
import '../../features/wallet/cashback_screen.dart';
import '../../features/wallet/receipt_screen.dart';
import '../../features/wallet/transactions_screen.dart';
import '../../features/wallet/wallet_screen.dart';
import '../../shared/widgets/app_shell.dart';

const _publicPaths = {
  '/services',
  '/offers',
  '/about',
  '/contact',
  '/privacy-policy',
  '/terms-and-conditions',
  '/refund-policy',
  '/cookie-policy',
  '/disclaimer',
  '/auth',
  '/reset-password',
};

final _rootNavKey = GlobalKey<NavigatorState>();

bool isPublicRoutePath(String location) {
  final path = Uri.tryParse(location)?.path ?? location;
  if (_publicPaths.contains(path)) return true;
  if (path.startsWith('/services/')) return true;
  return false;
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (_, _) {
    authNotifier.value += 1;
  });

  return GoRouter(
    navigatorKey: _rootNavKey,
    initialLocation: '/auth',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      if (!auth.initialized) return null;
      final path = state.uri.path;
      final isPublic = isPublicRoutePath(path);

      if (!auth.isAuthenticated) {
        if (path == '/' || !isPublic) return '/auth?mode=login';
        return null;
      }
      if (auth.isAuthenticated && (path == '/' || path == '/auth')) {
        return '/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/auth?mode=login'),
      GoRoute(path: '/services', builder: (_, _) => const ServicesScreen()),
      GoRoute(
        path: '/services/:slug',
        builder: (_, state) =>
            ServiceDetailScreen(slug: state.pathParameters['slug'] ?? ''),
      ),
      GoRoute(path: '/offers', builder: (_, _) => const OffersScreen()),
      GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
      GoRoute(path: '/contact', builder: (_, _) => const ContactScreen()),
      GoRoute(
        path: '/privacy-policy',
        builder: (_, _) => const LegalPageScreen(kind: 'privacy'),
      ),
      GoRoute(
        path: '/terms-and-conditions',
        builder: (_, _) => const LegalPageScreen(kind: 'terms'),
      ),
      GoRoute(
        path: '/refund-policy',
        builder: (_, _) => const LegalPageScreen(kind: 'refund'),
      ),
      GoRoute(
        path: '/cookie-policy',
        builder: (_, _) => const LegalPageScreen(kind: 'cookies'),
      ),
      GoRoute(
        path: '/disclaimer',
        builder: (_, _) => const LegalPageScreen(kind: 'disclaimer'),
      ),
      GoRoute(
        path: '/auth',
        builder: (_, state) {
          final modeStr = state.uri.queryParameters['mode'];
          final mode = modeStr == 'register'
              ? AuthMode.register
              : modeStr == 'forgot'
              ? AuthMode.forgot
              : AuthMode.login;
          return AuthScreen(initialMode: mode);
        },
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, _) => const ResetPasswordScreen(),
      ),

      // Authenticated bottom-navigation shell: Home, Pay, Wallet, History, More
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            AppShellScaffold(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (_, _) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/pay',
                builder: (_, state) => PayScreen(
                  initialCategorySlug: state.uri.queryParameters['category'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/wallet', builder: (_, _) => const WalletScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (_, _) => const TransactionsScreen(),
              ),
              GoRoute(
                path: '/transactions',
                builder: (_, _) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),

      // Authenticated secondary & detail routes
      GoRoute(
        path: '/pay/:providerId',
        builder: (_, state) => PayProviderScreen(
          providerId: state.pathParameters['providerId'] ?? '',
          initialConsumer: state.uri.queryParameters['consumer'],
        ),
      ),
      GoRoute(
        path: '/transactions/:paymentId',
        builder: (_, state) => ReceiptScreen(
          paymentId: state.pathParameters['paymentId'] ?? '',
          justPaid: state.uri.queryParameters['success'] == 'true',
        ),
      ),
      GoRoute(path: '/billers', builder: (_, _) => const BillersScreen()),
      GoRoute(path: '/cashback', builder: (_, _) => const CashbackScreen()),
      GoRoute(path: '/rewards', builder: (_, _) => const RewardsScreen()),
      GoRoute(path: '/referral', builder: (_, _) => const ReferralScreen()),
      GoRoute(path: '/reminders', builder: (_, _) => const RemindersScreen()),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/kyc', builder: (_, _) => const KycScreen()),
      GoRoute(path: '/support', builder: (_, _) => const SupportScreen()),
    ],
  );
});
