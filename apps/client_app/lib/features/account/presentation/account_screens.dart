import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/config/app_branding.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/providers/portal_data_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final p = ref.watch(portalSnapshotProvider).profile;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Text('Profile & Home Branch', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              CircleAvatar(radius: 34, backgroundColor: t.primary.withValues(alpha: 0.14), child: Text(p.initials, style: AwText.s(22, weight: FontWeight.w800, color: t.primaryFgAccent))),
              const SizedBox(height: 10),
              Text(p.fullName, style: AwText.s(18, weight: FontWeight.w800, color: t.text)),
              Text('${p.email} · ${p.phone}', style: AwText.s(12, color: t.textMuted)),
              const Divider(height: 24),
              _Row('Client Code', p.clientCode),
              _Row('KYC Status', p.kycStatus),
              _Row('Home Branch', '${p.homeBranch.name} (${p.homeBranch.code})'),
              _Row('Branch City', '${p.homeBranch.city}, ${p.homeBranch.region}'),
              _Row('Branch Support', p.homeBranch.phone),
              _Row('Operating Currency', MfiPartnerBranding.active.currency),
            ],
          ),
        ),
      ],
    );
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final locale = ref.watch(localeProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    // NOTE: Preferred Currency switcher is intentionally REMOVED for single-currency MFI.
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Text('Settings', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        AwGlassCard(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(LucideIcons.moon),
                title: const Text('Dark Mode'),
                value: isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              ),
              ListTile(
                leading: const Icon(LucideIcons.globe),
                title: const Text('Language'),
                subtitle: Text(locale == 'fr' ? 'Français' : 'English'),
                trailing: TextButton(
                  onPressed: () => ref.read(localeProvider.notifier).toggleLocale(),
                  child: const Text('Switch'),
                ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.banknote),
                title: const Text('Operating Currency'),
                subtitle: Text('${MfiPartnerBranding.active.currency} (Locked by MFI)'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AwGlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Member Plan', style: AwText.s(18, weight: FontWeight.w800, color: context.aw.text)),
                const SizedBox(height: 6),
                Text('Active · Standard MFI Member Account (0 FCFA/month)', style: AwText.s(13, color: context.aw.textMuted)),
              ],
            ),
          ),
        ],
      );
}

class ReferralScreen extends ConsumerWidget {
  const ReferralScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(portalSnapshotProvider).profile.clientCode;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Invite Friends & Earn Rewards', style: AwText.s(18, weight: FontWeight.w800, color: context.aw.text)),
              const SizedBox(height: 8),
              Text('Share your member code: $code', style: AwText.s(14, weight: FontWeight.w700, color: context.aw.primaryFgAccent)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final String k;
  final String v;
  const _Row(this.k, this.v);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: AwText.s(12, color: context.aw.textMuted)),
          Flexible(child: Text(v, textAlign: TextAlign.end, style: AwText.s(13, weight: FontWeight.w700, color: context.aw.text))),
        ]),
      );
}
