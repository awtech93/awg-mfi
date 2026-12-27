import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/config/app_branding.dart';
import 'core/l10n/app_strings.dart';
import 'core/providers/portal_data_provider.dart';
import 'core/theme/theme_factory.dart';
import 'features/account/presentation/account_screens.dart';
import 'features/account/presentation/notifications_screen.dart';
import 'features/advisor/presentation/advisor_screen.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/auth/presentation/splash_screen.dart';
import 'features/education/presentation/education_screens.dart';
import 'features/goals/presentation/goals_screens.dart';
import 'features/insurance/presentation/insurance_screens.dart';
import 'features/loans/presentation/loans_screens.dart';
import 'features/report/presentation/report_screens.dart';
import 'features/savings_products/presentation/savings_products_screens.dart';
import 'features/shell/app_portal_shell.dart';
import 'features/wallet/presentation/wallet_screens.dart';

final _routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/auth', builder: (_, __) => const BrandedAuthScreen()),
      GoRoute(path: '/auth/signup', builder: (_, __) => const BrandedAuthScreen(initialSignUp: true)),
      GoRoute(path: '/app/tim', builder: (_, __) => const AdvisorScreen(isDrawerMode: false)),
      ShellRoute(
        builder: (context, state, child) => AppPortalShell(
          currentLocation: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(path: '/app', builder: (_, __) => const GoalsDashboardScreen()),
          GoRoute(path: '/app/goals/create', builder: (_, __) => const CreateGoalScreen()),
          GoRoute(
            path: '/app/goals/:goalId',
            builder: (_, s) => GoalDetailsScreen(goalId: s.pathParameters['goalId'] ?? ''),
          ),
          GoRoute(
            path: '/app/goals/:goalId/savings',
            builder: (_, s) => GoalSavingsBreakdownScreen(goalId: s.pathParameters['goalId'] ?? ''),
          ),
          GoRoute(
            path: '/app/goals/:goalId/plan',
            builder: (_, s) => GoalPlanScreen(goalId: s.pathParameters['goalId'] ?? ''),
          ),
          // Savings Products (Replaces AWG Markets)
          GoRoute(path: '/app/savings-products', builder: (_, __) => const SavingsProductsScreen()),
          GoRoute(
            path: '/app/savings-products/:productId',
            builder: (_, s) => SavingsProductDetailsScreen(
              productId: s.pathParameters['productId'] ?? '',
            ),
          ),
          // Preserved Loans
          GoRoute(path: '/app/loans', builder: (_, __) => const LoansScreen()),
          GoRoute(path: '/app/loan-products', builder: (_, __) => const LoanProductsScreen()),
          GoRoute(
            path: '/app/loans/borrow',
            builder: (_, s) => LoanBorrowScreen(productId: s.uri.queryParameters['product']),
          ),
          // Preserved Insurance
          GoRoute(path: '/app/insurance', builder: (_, __) => const InsuranceScreen()),
          GoRoute(path: '/app/insurance-products', builder: (_, __) => const InsuranceMarketplaceScreen()),
          // Report, Single-Currency Wallet, Education, Account
          GoRoute(path: '/app/report', builder: (_, __) => const WealthReportScreen()),
          GoRoute(path: '/app/wallet', builder: (_, __) => const WalletScreen()),
          GoRoute(path: '/app/education', builder: (_, __) => const EducationScreen()),
          GoRoute(path: '/app/subscription', builder: (_, __) => const SubscriptionScreen()),
          GoRoute(path: '/app/referral', builder: (_, __) => const ReferralScreen()),
          GoRoute(path: '/app/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/app/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(path: '/app/notifications', builder: (_, __) => const NotificationsScreen()),
        ],
      ),
    ],
  );
});

class AwgMfiClientApp extends ConsumerWidget {
  const AwgMfiClientApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(_routerProvider);
    final brand = MfiPartnerBranding.active;
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    AppStrings.currentLocale = locale;

    return MaterialApp.router(
      title: brand.appName,
      debugShowCheckedModeBanner: false,
      locale: Locale(locale),
      supportedLocales: const [Locale('en'), Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: FiThemeFactory.buildLightTheme(),
      darkTheme: FiThemeFactory.buildDarkTheme(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => AppLocaleScope(
        locale: locale,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
