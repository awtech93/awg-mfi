import '../../../core/l10n/app_strings.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/providers/portal_data_provider.dart';
import '../../../core/utils/currency_formatter.dart';

class InsuranceScreen extends ConsumerWidget {
  const InsuranceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Insurance', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
            ElevatedButton.icon(
              onPressed: () => context.go('/app/insurance-products'),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Enroll'),
              style: ElevatedButton.styleFrom(backgroundColor: t.primary, foregroundColor: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final pol in portal.insurancePolicies)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AwGlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(pol.productName, style: AwText.s(15, weight: FontWeight.w700, color: t.text))),
                      const AwStatusPill(status: 'on-track'),
                    ],
                  ),
                  Text('${pol.policyNumber} · ${pol.insurerName}', style: AwText.s(12, color: t.textMuted)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Coverage: ${CurrencyFormatter.format(pol.coverageAmount)}',
                          style: AwText.s(12, weight: FontWeight.w700, color: t.primaryFgAccent)),
                      Text('Exp. ${DateFormat('MMM y').format(pol.endDate)}',
                          style: AwText.s(11, color: t.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: () {
                        ref.read(portalSnapshotProvider.notifier).submitClaim(
                              policyId: pol.id,
                              careType: 'consultation',
                              amount: 25000,
                              description: 'Medical consultation claim',
                            );
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Claim submitted for branch review.')));
                      },
                      child: const Text('Submit Claim'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class InsuranceMarketplaceScreen extends ConsumerWidget {
  const InsuranceMarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final products = ref.watch(portalSnapshotProvider).insuranceProducts;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Text('Insurance Products', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        for (final p in products)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AwGlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
                  Text('${p.category} · ${p.insurerName}', style: AwText.s(12, color: t.textMuted)),
                  const SizedBox(height: 6),
                  Text(p.description, style: AwText.s(12, color: t.text)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${CurrencyFormatter.format(p.annualPremium)}/yr',
                          style: AwText.s(14, weight: FontWeight.w800, color: const Color(0xFF059669))),
                      ElevatedButton(
                        onPressed: () {
                          ref.read(portalSnapshotProvider.notifier).subscribeInsurance(
                                product: p,
                                beneficiaryName: 'Family Member',
                              );
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Subscribed to ${p.name}.')));
                          context.go('/app/insurance');
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: t.primary, foregroundColor: Colors.white),
                        child: const Text('Subscribe'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
