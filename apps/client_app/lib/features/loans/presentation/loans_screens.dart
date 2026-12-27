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

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final loans = portal.loans;
    final totalOut = loans.where((l) => l.status == 'active').fold<double>(0, (s, l) => s + l.outstandingBalance);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Loans & Credit', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
            ElevatedButton.icon(
              onPressed: () => context.go('/app/loan-products'),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: const Text('Apply'),
              style: ElevatedButton.styleFrom(backgroundColor: t.primary, foregroundColor: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AwColoredKpi(
                label: 'Active Balance',
                value: CurrencyFormatter.formatCompact(totalOut),
                icon: LucideIcons.banknote,
                gradientColors: [t.primary, t.primaryDeep],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AwColoredKpi(
                label: 'Savings Collateral',
                value: CurrencyFormatter.formatCompact(portal.totalGoalSavings * 0.8),
                icon: LucideIcons.shieldCheck,
                gradientColors: const [Color(0xFF059669), Color(0xFF115E59)],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final loan in loans)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AwGlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(loan.name, style: AwText.s(15, weight: FontWeight.w700, color: t.text))),
                      AwStatusPill(status: loan.status == 'active' ? 'on-track' : loan.status),
                    ],
                  ),
                  Text('${loan.productName} · ${loan.annualInterestRate}% p.a.',
                      style: AwText.s(12, color: t.textMuted)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Outstanding: ${CurrencyFormatter.format(loan.outstandingBalance)}',
                          style: AwText.s(13, weight: FontWeight.w700, color: t.primaryFgAccent)),
                      Text('Due ${DateFormat('MMM d').format(loan.nextDueDate)}',
                          style: AwText.s(11, color: t.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AwProgressBar(
                    value: loan.totalRepayable > 0
                        ? (loan.totalRepaid / loan.totalRepayable * 100).clamp(0, 100)
                        : 0,
                  ),
                  if (loan.status == 'active') ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: () {
                          final err = ref.read(portalSnapshotProvider.notifier).repayLoan(loan.id, loan.installmentAmount);
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(err ?? 'Installment paid (${CurrencyFormatter.format(loan.installmentAmount)}).'),
                          ));
                        },
                        child: Text('Pay ${CurrencyFormatter.format(loan.installmentAmount)}'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class LoanProductsScreen extends ConsumerWidget {
  const LoanProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final products = ref.watch(portalSnapshotProvider).loanProducts;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Text('Loan Products', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        for (final p in products)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AwGlassCard(
              padding: const EdgeInsets.all(16),
              onTap: () => context.go('/app/loans/borrow?product=${p.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(p.name, style: AwText.s(15, weight: FontWeight.w700, color: t.text))),
                      Text('${p.annualInterestRate}% p.a.',
                          style: AwText.s(14, weight: FontWeight.w800, color: t.primaryFgAccent)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(p.description, style: AwText.s(12, color: t.textMuted)),
                  const SizedBox(height: 8),
                  Text(
                    p.collateralMode == 'portfolio_backed'
                        ? 'Savings-Goal Backed · Up to ${p.maxLtvPct.round()}% LTV'
                        : 'Unsecured Working Capital',
                    style: AwText.s(11, weight: FontWeight.w700, color: const Color(0xFF059669)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class LoanBorrowScreen extends ConsumerStatefulWidget {
  final String? productId;
  const LoanBorrowScreen({super.key, this.productId});

  @override
  ConsumerState<LoanBorrowScreen> createState() => _LoanBorrowScreenState();
}

class _LoanBorrowScreenState extends ConsumerState<LoanBorrowScreen> {
  final _nameCtrl = TextEditingController(text: 'Working Capital Loan');
  final _amtCtrl = TextEditingController(text: '150000');
  int _term = 6;
  final Set<String> _selectedGoals = {};

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final product = portal.findLoanProduct(widget.productId);
    if (product == null) return const SizedBox.shrink();
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Text('Apply · ${product.name}', style: AwText.s(19, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Loan Purpose / Name')),
              const SizedBox(height: 10),
              TextField(controller: _amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (XAF)')),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in product.termMonthsList)
                    ChoiceChip(label: Text('${m}M'), selected: _term == m, onSelected: (_) => setState(() => _term = m)),
                ],
              ),
              if (product.collateralMode == 'portfolio_backed') ...[
                const SizedBox(height: 12),
                Text('Select Savings Goals as Collateral (${product.maxLtvPct.round()}% LTV)',
                    style: AwText.s(12, weight: FontWeight.w700, color: t.text)),
                for (final g in portal.goals)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _selectedGoals.contains(g.id),
                    title: Text(g.title),
                    subtitle: Text(CurrencyFormatter.format(g.totalBalance)),
                    onChanged: (v) => setState(() => v == true ? _selectedGoals.add(g.id) : _selectedGoals.remove(g.id)),
                  ),
              ],
              const SizedBox(height: 12),
              Text(
                amt > 2000000
                    ? 'Note: Loans above 2,000,000 XAF route to the HQ Credit Committee.'
                    : 'Note: Loans up to 2,000,000 XAF are approved at your Home Branch.',
                style: AwText.s(11, color: t.textMuted),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () {
                  ref.read(portalSnapshotProvider.notifier).applyForLoan(
                        product: product,
                        name: _nameCtrl.text.trim(),
                        amount: amt,
                        termMonths: _term,
                        collateralGoalIds: _selectedGoals.toList(),
                      );
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Loan application submitted.')));
                  context.go('/app/loans');
                },
                style: ElevatedButton.styleFrom(backgroundColor: t.primary, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
                child: const Text('Submit Application'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
