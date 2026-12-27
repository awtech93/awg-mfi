import '../../../core/l10n/app_strings.dart';
import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/providers/portal_data_provider.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../goals/domain/savings_compounding_engine.dart';

// =============================================================================
// 1. SAVINGS PRODUCTS SCREEN (`/app/savings-products`) — Replaces AWG Markets
// =============================================================================

class SavingsProductsScreen extends ConsumerStatefulWidget {
  const SavingsProductsScreen({super.key});

  @override
  ConsumerState<SavingsProductsScreen> createState() =>
      _SavingsProductsScreenState();
}

class _SavingsProductsScreenState extends ConsumerState<SavingsProductsScreen> {
  String _selectedType = 'all';
  String _query = '';
  int _carouselPage = 0;
  Timer? _carouselTimer;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carouselTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() => _carouselPage = (_carouselPage + 1) % 2);
    });
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final products = ref.watch(portalSnapshotProvider).savingsProducts;
    final types = <String>{for (final p in products) p.typeName}.toList();

    final filtered = products.where((p) {
      if (_selectedType != 'all' && p.typeName != _selectedType) return false;
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return p.name.toLowerCase().contains(q) ||
            p.code.toLowerCase().contains(q) ||
            p.typeName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final avgRate = products.isNotEmpty
        ? products.fold<double>(0, (s, p) => s + p.annualInterestRate) /
            products.length
        : 0.0;
    final topProduct = products.isNotEmpty
        ? products.reduce((a, b) => a.annualInterestRate >= b.annualInterestRate ? a : b)
        : kDefaultMfiSavingsProducts.first;
    final flexibleCount = products.where((p) => !p.isLocked).length;
    final lockedCount = products.length - flexibleCount;

    final kpis = [
      _SavKpiData(
        icon: LucideIcons.piggyBank,
        label: 'Savings Products',
        value: '${products.length}',
        sub: '${types.length} categories',
        colors: [t.primary, t.primaryDeep],
      ),
      _SavKpiData(
        icon: LucideIcons.percent,
        label: 'Avg. Annual Rate',
        value: '${avgRate.toStringAsFixed(2)}%',
        sub: 'interest per year',
        colors: const [Color(0xFF059669), Color(0xFF115E59)],
      ),
      _SavKpiData(
        icon: LucideIcons.sparkles,
        label: 'Top Yield',
        value: '${topProduct.annualInterestRate.toStringAsFixed(1)}%',
        sub: topProduct.code,
        colors: const [Color(0xFFD97706), Color(0xFF9A3412)],
      ),
      _SavKpiData(
        icon: LucideIcons.lock,
        label: 'Access Mix',
        value: '$flexibleCount / $lockedCount',
        sub: 'flexible vs fixed',
        colors: const [Color(0xFF0369A1), Color(0xFF1E3A8A)],
      ),
    ];

    final visibleKpis = _carouselPage == 0 ? kpis.sublist(0, 2) : kpis.sublist(2, 4);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
          child: Text(
            'Savings Products',
            style: AwText.s(20, weight: FontWeight.w700, color: t.text),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: Row(
            key: ValueKey<int>(_carouselPage),
            children: [
              Expanded(child: _SavKpiCard(item: visibleKpis[0])),
              const SizedBox(width: 10),
              Expanded(child: _SavKpiCard(item: visibleKpis[1])),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(2, (idx) {
            final active = idx == _carouselPage;
            return GestureDetector(
              onTap: () => setState(() => _carouselPage = idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: active ? 20 : 6,
                decoration: BoxDecoration(
                  color: active ? t.primaryFgAccent : t.textMuted.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(
                label: 'All',
                selected: _selectedType == 'all',
                onTap: () => setState(() => _selectedType = 'all'),
              ),
              for (final typeName in types) ...[
                const SizedBox(width: 8),
                _FilterPill(
                  label: typeName,
                  selected: _selectedType == typeName,
                  onTap: () => setState(() => _selectedType = typeName),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          height: 42,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: t.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(LucideIcons.search, size: 16, color: t.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: AwText.s(14, color: t.text),
                  decoration: InputDecoration(
                    hintText: 'Search savings products...',
                    hintStyle: AwText.s(13, color: t.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              if (_query.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                  child: Icon(LucideIcons.x, size: 15, color: t.textMuted),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Showing ${filtered.length} of ${products.length} savings products',
            style: AwText.s(11, color: t.textMuted),
          ),
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < filtered.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _SavingsProductCard(
            product: filtered[i],
            onTap: () => context.push('/app/savings-products/${filtered[i].id}'),
          ),
        ],
      ],
    );
  }
}

class _SavKpiData {
  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final List<Color> colors;
  const _SavKpiData({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.colors,
  });
}

class _SavKpiCard extends StatelessWidget {
  final _SavKpiData item;
  const _SavKpiCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: item.colors,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  item.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AwText.s(10,
                      weight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85)),
                ),
              ),
              Icon(item.icon, size: 15, color: Colors.white),
            ],
          ),
          const SizedBox(height: 6),
          Text(item.value,
              style: AwText.s(20, weight: FontWeight.w800, color: Colors.white)),
          Text(item.sub,
              style: AwText.s(10, color: Colors.white.withValues(alpha: 0.78))),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterPill({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? t.primary : t.secondary,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label,
            style: AwText.s(12,
                weight: FontWeight.w600,
                color: selected ? Colors.white : t.text)),
      ),
    );
  }
}

class _SavingsProductCard extends StatelessWidget {
  final SavingsProductItem product;
  final VoidCallback onTap;
  const _SavingsProductCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return AwGlassCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.code,
                        style: AwText.s(11,
                            weight: FontWeight.w700,
                            color: t.primaryFgAccent)),
                    const SizedBox(height: 2),
                    Text(product.name,
                        style: AwText.s(15,
                            weight: FontWeight.w700, color: t.text)),
                    Text(product.typeName,
                        style: AwText.s(12, color: t.textMuted)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: product.isLocked
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  product.liquidityLabel,
                  style: AwText.s(
                    11,
                    weight: FontWeight.w700,
                    color: product.isLocked
                        ? const Color(0xFFB45309)
                        : const Color(0xFF047857),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ANNUAL RATE',
                      style: AwText.s(10, color: t.textMuted)),
                  Text('${product.annualInterestRate.toStringAsFixed(2)}% p.a.',
                      style: AwText.s(17,
                          weight: FontWeight.w800,
                          color: const Color(0xFF059669))),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('MIN. OPENING',
                      style: AwText.s(10, color: t.textMuted)),
                  Text(CurrencyFormatter.format(product.minOpeningDeposit),
                      style: AwText.s(13,
                          weight: FontWeight.w700, color: t.text)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(LucideIcons.refreshCw, size: 12, color: t.textMuted),
              const SizedBox(width: 4),
              Text('Compounded ${product.compoundingFrequency.label}',
                  style: AwText.s(11, color: t.textMuted)),
              const Spacer(),
              Text(
                product.earlyWithdrawalPenaltyPct > 0
                    ? 'Early fee: ${product.earlyWithdrawalPenaltyPct}%'
                    : 'Zero withdrawal fee',
                style: AwText.s(11, color: t.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 2. SAVINGS PRODUCT DETAILS (`/app/savings-products/:productId`)
// =============================================================================

class SavingsProductDetailsScreen extends ConsumerStatefulWidget {
  final String productId;
  const SavingsProductDetailsScreen({super.key, required this.productId});

  @override
  ConsumerState<SavingsProductDetailsScreen> createState() =>
      _SavingsProductDetailsScreenState();
}

class _SavingsProductDetailsScreenState
    extends ConsumerState<SavingsProductDetailsScreen> {
  int _termMonths = 12;
  double _monthlyDeposit = 25000;

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final product = portal.findSavingsProduct(widget.productId) ??
        kDefaultMfiSavingsProducts.first;

    final projection = SavingsCompoundingEngine.project(
      initialDeposit: product.minOpeningDeposit,
      recurringAmount: _monthlyDeposit,
      recurringFrequency: 'monthly',
      product: product,
      termMonths: _termMonths,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton.outlined(
            onPressed: () => context.canPop()
                ? context.pop()
                : context.go('/app/savings-products'),
            icon: const Icon(LucideIcons.arrowLeft, size: 18),
          ),
        ),
        const SizedBox(height: 8),
        Text('${product.code} · ${product.typeName.toUpperCase()}',
            style: AwText.s(11, weight: FontWeight.w700, color: t.primaryFgAccent)),
        const SizedBox(height: 4),
        Text(product.name,
            style: AwText.s(22, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 6),
        Text(product.description,
            style: AwText.s(13, color: t.textMuted, height: 1.4)),
        const SizedBox(height: 14),
        AwGlassCard(
          variant: GlassCardVariant.primary,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ANNUAL INTEREST RATE',
                  style: AwText.s(11,
                      weight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.8))),
              const SizedBox(height: 6),
              Text('${product.annualInterestRate.toStringAsFixed(2)}% p.a.',
                  style: AwText.s(34,
                      weight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text('Compounding: ${product.compoundingFrequency.label}',
                      style: AwText.s(12,
                          color: Colors.white.withValues(alpha: 0.9))),
                  Text('Access: ${product.liquidityLabel}',
                      style: AwText.s(12,
                          color: Colors.white.withValues(alpha: 0.9))),
                  Text(
                      'Eff. Yield: ${projection.effectiveAnnualYieldPct.toStringAsFixed(2)}%',
                      style: AwText.s(12,
                          color: const Color(0xFF6EE7B7),
                          weight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Savings Growth Simulator',
                  style: AwText.s(16, weight: FontWeight.w700, color: t.text)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in [6, 12, 24, 36, 60])
                    ChoiceChip(
                      label: Text(m < 12 ? '${m}M' : '${m ~/ 12}Y'),
                      selected: _termMonths == m,
                      onSelected: (_) => setState(() => _termMonths = m),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Monthly deposit',
                      style: AwText.s(12, color: t.textMuted)),
                  Text(CurrencyFormatter.format(_monthlyDeposit),
                      style: AwText.s(13,
                          weight: FontWeight.w700, color: t.text)),
                ],
              ),
              Slider(
                min: 5000,
                max: 250000,
                divisions: 49,
                value: _monthlyDeposit,
                onChanged: (v) => setState(() => _monthlyDeposit = v),
              ),
              SizedBox(
                height: 170,
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (final pt in projection.schedule)
                            FlSpot(pt.month.toDouble(), pt.totalBalance),
                        ],
                        isCurved: true,
                        color: const Color(0xFF059669),
                        barWidth: 3,
                        dotData: const FlDotData(show: false),
                      ),
                      LineChartBarData(
                        spots: [
                          for (final pt in projection.schedule)
                            FlSpot(pt.month.toDouble(), pt.principalDeposited),
                        ],
                        isCurved: true,
                        color: t.primary,
                        barWidth: 2,
                        dashArray: [5, 5],
                        dotData: const FlDotData(show: false),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Principal',
                            style: AwText.s(11, color: t.textMuted)),
                        Text(CurrencyFormatter.format(projection.totalPrincipal),
                            style: AwText.s(13,
                                weight: FontWeight.w700, color: t.text)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Est. Interest',
                            style: AwText.s(11, color: t.textMuted)),
                        Text(
                            '+${CurrencyFormatter.format(projection.totalInterest)}',
                            style: AwText.s(13,
                                weight: FontWeight.w700,
                                color: const Color(0xFF059669))),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Maturity Value',
                            style: AwText.s(11, color: t.textMuted)),
                        Text(CurrencyFormatter.format(projection.maturityBalance),
                            style: AwText.s(13,
                                weight: FontWeight.w800,
                                color: t.primaryFgAccent)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Terms & Conditions',
                  style: AwText.s(16, weight: FontWeight.w700, color: t.text)),
              const SizedBox(height: 10),
              _TermRow('Min. Opening Deposit',
                  CurrencyFormatter.format(product.minOpeningDeposit)),
              _TermRow('Min. Recurring Deposit',
                  CurrencyFormatter.format(product.minRecurringDeposit)),
              _TermRow('Lock-in Period',
                  product.lockInMonths > 0 ? '${product.lockInMonths} months' : 'None (Flexible)'),
              _TermRow('Early Withdrawal Penalty',
                  '${product.earlyWithdrawalPenaltyPct.toStringAsFixed(1)}%'),
              _TermRow('Notice Period',
                  product.noticePeriodDays > 0 ? '${product.noticePeriodDays} days' : 'Instant'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: () => context.go('/app/goals/create'),
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text('Start a Goal with Savings Products'),
          style: ElevatedButton.styleFrom(
            backgroundColor: t.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }
}

class _TermRow extends StatelessWidget {
  final String label;
  final String value;
  const _TermRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AwText.s(13, color: t.textMuted)),
          Text(value, style: AwText.s(13, weight: FontWeight.w700, color: t.text)),
        ],
      ),
    );
  }
}
