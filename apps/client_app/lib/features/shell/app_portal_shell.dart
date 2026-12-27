import 'dart:ui';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/aw/aw_tokens.dart';
import '../../core/config/app_branding.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/providers/portal_data_provider.dart';
import '../advisor/presentation/advisor_screen.dart';
import '../advisor/presentation/widgets/glowing_orb_widget.dart';
import '../goals/presentation/goals_screens.dart';

class AppPortalShell extends ConsumerStatefulWidget {
  final Widget? child;
  final String currentLocation;

  const AppPortalShell({
    super.key,
    this.child,
    this.currentLocation = '/app',
  });

  @override
  ConsumerState<AppPortalShell> createState() => _AppPortalShellState();
}

class _AppPortalShellState extends ConsumerState<AppPortalShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String get _activeTabPath {
    final loc = widget.currentLocation;
    if (loc.startsWith('/app/loans') || loc.startsWith('/app/loan-products')) return '/app/loans';
    if (loc.startsWith('/app/insurance')) return '/app/insurance';
    if (loc.startsWith('/app/report')) return '/app/report';
    if (loc.startsWith('/app/wallet')) return '/app/wallet';
    if (loc == '/app' || loc.startsWith('/app/goals')) return '/app';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final brand = MfiPartnerBranding.active;
    final portal = ref.watch(portalSnapshotProvider);
    final locale = ref.watch(localeProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final unread = ref.watch(unreadNotificationCountProvider);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark ? const Color(0xFF07111A) : const Color(0xFFF6FAFC),
      drawer: _buildDrawer(context, t, brand, portal, locale, isDark),
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [Color(0xFF060E16), Color(0xFF0A1622), Color(0xFF081921)]
                        : const [Color(0xFFFCFEFF), Color(0xFFF2F8FB), Color(0xFFEBF5F7)],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF081420).withValues(alpha: 0.72)
                            : Colors.white.withValues(alpha: 0.72),
                        border: Border(
                          bottom: BorderSide(color: t.border),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => context.go('/app'),
                            child: Row(
                              children: [
                                Image.asset(
                                  isDark ? brand.logoDarkAsset : brand.logoLightAsset,
                                  height: 30,
                                  errorBuilder: (_, __, ___) => Text(
                                    brand.appName,
                                    style: AwText.s(15, weight: FontWeight.w800, color: t.primary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  useSafeArea: true,
                                  builder: (_) => const FractionallySizedBox(
                                    heightFactor: 0.92,
                                    child: AdvisorScreen(isDrawerMode: true),
                                  ),
                                ),
                                child: const SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Center(child: GlowingOrbWidget(size: 26)),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: Icon(isDark ? LucideIcons.sun : LucideIcons.moon, size: 18),
                                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
                              ),
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  IconButton(
                                    icon: const Icon(LucideIcons.bell, size: 18),
                                    onPressed: () => context.go('/app/notifications'),
                                  ),
                                  if (unread > 0)
                                    Positioned(
                                      right: 8,
                                      top: 8,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFEF4444),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text('$unread',
                                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                                      ),
                                    ),
                                ],
                              ),
                              IconButton(
                                icon: const Icon(LucideIcons.menu, size: 20),
                                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 768),
                      child: widget.child ?? const GoalsDashboardScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [const Color(0xFF0A3A4C), const Color(0xFF072633)]
                  : [t.primary, t.primaryDeep],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                children: [
                  _NavTab(icon: LucideIcons.target, label: AppStrings.of(locale, 'nav.goals'), active: _activeTabPath == '/app', primary: t.primary, onTap: () => context.go('/app')),
                  _NavTab(icon: LucideIcons.banknote, label: AppStrings.of(locale, 'nav.loans'), active: _activeTabPath == '/app/loans', primary: t.primary, onTap: () => context.go('/app/loans')),
                  _NavTab(icon: LucideIcons.shieldCheck, label: AppStrings.of(locale, 'nav.insurance'), active: _activeTabPath == '/app/insurance', primary: t.primary, onTap: () => context.go('/app/insurance')),
                  _NavTab(icon: LucideIcons.chartColumn, label: AppStrings.of(locale, 'nav.report'), active: _activeTabPath == '/app/report', primary: t.primary, onTap: () => context.go('/app/report')),
                  _NavTab(icon: LucideIcons.wallet, label: AppStrings.of(locale, 'nav.wallet'), active: _activeTabPath == '/app/wallet', primary: t.primary, onTap: () => context.go('/app/wallet')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, AwTokens t, MfiPartnerBranding brand, PortalSnapshotState portal, String locale, bool isDark) {
    void go(String route) {
      Navigator.pop(context);
      context.go(route);
    }

    return Drawer(
      width: 300,
      backgroundColor: t.surface,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: t.primary.withValues(alpha: 0.14),
                    child: Text(portal.profile.initials, style: AwText.s(15, weight: FontWeight.w800, color: t.primaryFgAccent)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(portal.profile.fullName, style: AwText.s(14, weight: FontWeight.w700, color: t.text)),
                        Text('${portal.profile.homeBranch.code} · ${portal.profile.clientCode}',
                            style: AwText.s(11, color: t.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                children: [
                  ListTile(
                    leading: const GlowingOrbWidget(size: 24),
                    title: const Text('Financial Advisor V4.0'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () { Navigator.pop(context); context.push('/app/tim'); },
                  ),
                  // REPLACES AWG MARKETS
                  ListTile(
                    leading: Icon(LucideIcons.piggyBank, color: t.primaryFgAccent),
                    title: const Text('Savings Products'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/savings-products'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.banknote, color: t.primaryFgAccent),
                    title: const Text('Loans'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/loan-products'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.shieldCheck, color: t.primaryFgAccent),
                    title: const Text('Insurance'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/insurance-products'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.graduationCap, color: t.primaryFgAccent),
                    title: const Text('Education'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/education'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.user, color: t.primaryFgAccent),
                    title: const Text('Profile & Home Branch'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/profile'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.creditCard, color: t.primaryFgAccent),
                    title: const Text('Subscription'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/subscription'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.userPlus, color: t.primaryFgAccent),
                    title: const Text('Referral'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/referral'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.settings, color: t.primaryFgAccent),
                    title: const Text('Settings'),
                    trailing: const Icon(LucideIcons.chevronRight, size: 16),
                    onTap: () => go('/app/settings'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: t.danger,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () async {
                  Navigator.pop(context);
                  await ref.read(portalSnapshotProvider.notifier).signOut();
                  if (context.mounted) context.go('/auth');
                },
                icon: const Icon(LucideIcons.logOut, size: 16),
                label: const Text('Sign Out'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color primary;
  final VoidCallback onTap;
  const _NavTab({required this.icon, required this.label, required this.active, required this.primary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: active ? Colors.white : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: active ? primary : Colors.white.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 2),
            Text(label, style: AwText.s(10.5, weight: active ? FontWeight.w700 : FontWeight.w500, color: active ? Colors.white : Colors.white.withValues(alpha: 0.7))),
          ],
        ),
      ),
    );
  }
}
