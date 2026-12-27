import '../../../core/l10n/app_strings.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/providers/portal_data_provider.dart';
import '../../../core/utils/currency_formatter.dart';

/// MFI Savings Report (replaces AWG Investment Wealth Report).
class WealthReportScreen extends ConsumerStatefulWidget {
  const WealthReportScreen({super.key});

  @override
  ConsumerState<WealthReportScreen> createState() => _WealthReportScreenState();
}

class _WealthReportScreenState extends ConsumerState<WealthReportScreen> {
  String _tab = 'goal'; // goal | type | product

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final total = portal.totalGoalSavings;
    final principal = portal.totalGoalPrincipal;
    final interest = portal.totalGoalInterest;

    final Map<String, double> byType = {};
    final Map<String, double> byProduct = {};
    for (final g in portal.goals) {
      byType[g.savingsTypeName] = (byType[g.savingsTypeName] ?? 0) + g.totalBalance;
      byProduct[g.savingsProductName] =
          (byProduct[g.savingsProductName] ?? 0) + g.totalBalance;
    }

    final items = switch (_tab) {
      'type' => byType.entries.map((e) => (e.key, e.value)).toList(),
      'product' => byProduct.entries.map((e) => (e.key, e.value)).toList(),
      _ => portal.goals.map((g) => (g.title, g.totalBalance)).toList(),
    }..sort((a, b) => b.$2.compareTo(a.$2));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        Text('Savings Report',
            style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AwColoredKpi(
                label: 'Total Savings',
                value: CurrencyFormatter.formatCompact(total),
                icon: LucideIcons.piggyBank,
                gradientColors: [t.primary, t.primaryDeep],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AwColoredKpi(
                label: 'Interest Earned',
                value: '+${CurrencyFormatter.formatCompact(interest)}',
                icon: LucideIcons.trendingUp,
                gradientColors: const [Color(0xFF059669), Color(0xFF115E59)],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: AwGlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Principal', style: AwText.s(11, color: t.textMuted)),
                    Text(CurrencyFormatter.format(principal),
                        style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AwGlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Active Goals', style: AwText.s(11, color: t.textMuted)),
                    Text('${portal.goals.length}',
                        style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Allocation Breakdown',
                  style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final tab in [
                    ('goal', 'By Goal'),
                    ('type', 'By Savings Type'),
                    ('product', 'By Product'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(tab.$2),
                        selected: _tab == tab.$1,
                        onSelected: (_) => setState(() => _tab = tab.$1),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              for (final item in items) ...[
                Builder(builder: (_) {
                  final pct = total > 0 ? (item.$2 / total * 100) : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(item.$1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AwText.s(13,
                                      weight: FontWeight.w600, color: t.text)),
                            ),
                            Text(
                                '${CurrencyFormatter.format(item.$2)} (${pct.toStringAsFixed(0)}%)',
                                style: AwText.s(12,
                                    weight: FontWeight.w700,
                                    color: t.primaryFgAccent)),
                          ],
                        ),
                        const SizedBox(height: 5),
                        AwProgressBar(value: pct, height: 7),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
