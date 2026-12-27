import '../../../core/l10n/app_strings.dart';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/providers/portal_data_provider.dart';
import '../../../core/utils/currency_formatter.dart';
import '../domain/savings_compounding_engine.dart';

// =============================================================================
// 1. GOALS DASHBOARD (`/app`)
// =============================================================================
class GoalsDashboardScreen extends ConsumerStatefulWidget {
  const GoalsDashboardScreen({super.key});

  @override
  ConsumerState<GoalsDashboardScreen> createState() =>
      _GoalsDashboardScreenState();
}

class _GoalsDashboardScreenState extends ConsumerState<GoalsDashboardScreen> {
  String _tab = 'on-track';

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final goals = portal.goals;
    final onTrack = goals.where((g) => !g.isCompleted && g.onTrackStatus == 'on-track').toList();
    final offTrack = goals.where((g) => !g.isCompleted && g.onTrackStatus != 'on-track').toList();
    final completed = goals.where((g) => g.isCompleted).toList();
    final totalSaved = portal.totalGoalSavings;
    final totalTarget = portal.totalGoalTarget;
    final pct = totalTarget > 0 ? math.min(100.0, totalSaved / totalTarget * 100) : 0.0;

    final displayed = switch (_tab) {
      'off-track' => offTrack,
      'completed' => completed,
      _ => onTrack,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 12),
          child: Row(
            children: [
              Text('${_greeting()}, ',
                  style: AwText.s(18, weight: FontWeight.w500, color: t.textMuted)),
              Flexible(
                child: Text(portal.profile.firstName,
                    overflow: TextOverflow.ellipsis,
                    style: AwText.s(20,
                        weight: FontWeight.w700, color: t.primaryFgAccent)),
              ),
            ],
          ),
        ),
        AwGlassCard(
          variant: GlassCardVariant.primary,
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TOTAL SAVINGS GOALS',
                        style: AwText.s(11,
                            weight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.85))),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(CurrencyFormatter.format(totalSaved),
                          style: AwText.s(30,
                              weight: FontWeight.w900, color: Colors.white)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Target ${CurrencyFormatter.format(totalTarget)} · +${CurrencyFormatter.format(portal.totalGoalInterest)} interest',
                      style: AwText.s(11,
                          color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AwProgressRing(
                value: pct,
                size: 86,
                stroke: 8,
                strokeColor: const Color(0xFF0BDA6D),
                trackColor: Colors.white.withValues(alpha: 0.18),
                label: Text('${pct.round()}%',
                    style: AwText.s(16,
                        weight: FontWeight.w800, color: Colors.white)),
                sublabel: Text('Progress',
                    style: AwText.s(9,
                        color: Colors.white.withValues(alpha: 0.8))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('My Goals',
                style: AwText.s(16, weight: FontWeight.w700, color: t.text)),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => context.go('/app/goals/create'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: t.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.plus, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                    Text('Create Goal',
                        style: AwText.s(12,
                            weight: FontWeight.w600, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tab in [
                ('on-track', 'On Track', onTrack.length),
                ('off-track', 'Off Track', offTrack.length),
                ('completed', 'Completed', completed.length),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = tab.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: _tab == tab.$1 ? t.primary : t.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _tab == tab.$1 ? Colors.transparent : t.border,
                        ),
                      ),
                      child: Text('${tab.$2} (${tab.$3})',
                          style: AwText.s(12,
                              weight: FontWeight.w600,
                              color: _tab == tab.$1 ? Colors.white : t.text)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (displayed.isEmpty)
          AwGlassCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                Text('No goals in this view yet.',
                    style: AwText.s(14, color: t.textMuted)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => context.go('/app/goals/create'),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Create your first goal'),
                ),
              ],
            ),
          )
        else
          for (int i = 0; i < displayed.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _MfiGoalCard(
              goal: displayed[i],
              onTap: () => context.go('/app/goals/${displayed[i].id}'),
            ),
          ],
      ],
    );
  }
}

class _MfiGoalCard extends StatelessWidget {
  final SavingsGoal goal;
  final VoidCallback onTap;
  const _MfiGoalCard({required this.goal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return AwGlassCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(resolveAwCategoryIcon(goal.categoryIcon),
                    size: 20, color: t.primaryFgAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.title,
                        overflow: TextOverflow.ellipsis,
                        style: AwText.s(14, weight: FontWeight.w700, color: t.text)),
                    Text(
                      goal.isGroupGoal
                          ? '${goal.categoryName} · Group (${goal.members.length})'
                          : goal.categoryName,
                      style: AwText.s(12, color: t.textMuted),
                    ),
                  ],
                ),
              ),
              AwStatusPill(status: goal.isCompleted ? 'completed' : goal.onTrackStatus),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(CurrencyFormatter.format(goal.totalBalance),
                  style: AwText.s(18,
                      weight: FontWeight.w800, color: t.primaryFgAccent)),
              Text('of ${CurrencyFormatter.format(goal.targetAmount)}',
                  style: AwText.s(13, color: t.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          AwProgressBar(value: goal.progressPct),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${goal.progressPct.round()}% Complete',
                  style: AwText.s(12, weight: FontWeight.w600, color: t.text)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${goal.savingsProductCode} · ${goal.annualInterestRate.toStringAsFixed(1)}% p.a.',
                  style: AwText.s(11,
                      weight: FontWeight.w700,
                      color: const Color(0xFF047857)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 2. CORRECTED 3-STEP CREATE GOAL WIZARD (`/app/goals/create`)
//    Step 1: Goal Details & Schedule
//    Step 2: Select Linked MFI Savings Product + Live Interest Projection
//    Step 3: Review Terms & Confirm -> Done / Deposit Now
// =============================================================================
class CreateGoalScreen extends ConsumerStatefulWidget {
  const CreateGoalScreen({super.key});

  @override
  ConsumerState<CreateGoalScreen> createState() => _CreateGoalScreenState();
}

class _CreateGoalScreenState extends ConsumerState<CreateGoalScreen> {
  int _step = 0; // 0: Details, 1: Select Savings Product, 2: Review, 3: Done
  GoalCategoryItem _category = kDefaultGoalCategories.first;
  SavingsProductItem? _selectedProduct;
  final _titleCtrl = TextEditingController();
  final _targetCtrl = TextEditingController(text: '500000');
  final _initialCtrl = TextEditingController(text: '25000');
  final _recurringCtrl = TextEditingController(text: '25000');
  String _frequency = 'monthly';
  DateTime _targetDate = DateTime.now().add(const Duration(days: 365));
  bool _isGroup = false;
  String _withdrawalPolicy = 'creator_only';
  int _voteThreshold = 50;
  bool _acceptedTerms = false;
  String? _error;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetCtrl.dispose();
    _initialCtrl.dispose();
    _recurringCtrl.dispose();
    super.dispose();
  }

  double get _targetAmt => double.tryParse(_targetCtrl.text.replaceAll(',', '').trim()) ?? 0;
  double get _initialAmt => double.tryParse(_initialCtrl.text.replaceAll(',', '').trim()) ?? 0;
  double get _recurringAmt => double.tryParse(_recurringCtrl.text.replaceAll(',', '').trim()) ?? 0;
  int get _termMonths => math.max(1, (_targetDate.difference(DateTime.now()).inDays / 30.4375).round());

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final products = portal.savingsProducts;
    _selectedProduct ??= products.isNotEmpty ? products.first : kDefaultMfiSavingsProducts.first;
    final product = _selectedProduct!;
    final projection = SavingsCompoundingEngine.project(
      initialDeposit: _initialAmt,
      recurringAmount: _recurringAmt,
      recurringFrequency: _frequency,
      product: product,
      termMonths: _termMonths,
    );

    if (_step == 3) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AwGlassCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: Color(0xFFD1FAE5),
                  child: Icon(LucideIcons.circleCheck, size: 36, color: Color(0xFF059669)),
                ),
                const SizedBox(height: 16),
                Text('Goal Created!',
                    style: AwText.s(22, weight: FontWeight.w800, color: t.text)),
                const SizedBox(height: 6),
                Text(
                  '"${_titleCtrl.text.trim()}" is now linked to ${product.name} (${product.annualInterestRate.toStringAsFixed(1)}% p.a.).',
                  textAlign: TextAlign.center,
                  style: AwText.s(13, color: t.textMuted),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => context.go('/app'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Go to My Goals'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        Row(
          children: [
            IconButton.outlined(
              onPressed: () => _step == 0
                  ? context.go('/app')
                  : setState(() => _step -= 1),
              icon: const Icon(LucideIcons.arrowLeft, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Create Goal',
                      style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
                  Text(
                    switch (_step) {
                      0 => 'Step 1 of 3 · Goal Details & Schedule',
                      1 => 'Step 2 of 3 · Link Savings Product',
                      _ => 'Step 3 of 3 · Review & Confirm',
                    },
                    style: AwText.s(12, color: t.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AwProgressBar(value: ((_step + 1) / 3) * 100, height: 6),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE4E6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_error!,
                style: AwText.s(12, weight: FontWeight.w600, color: const Color(0xFFBE123C))),
          ),
        ],
        const SizedBox(height: 16),

        // ---------------- STEP 1: DETAILS & SCHEDULE ----------------
        if (_step == 0) ...[
          AwGlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Goal Category', style: AwText.s(13, weight: FontWeight.w700, color: t.text)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in kDefaultGoalCategories)
                      ChoiceChip(
                        label: Text(c.name),
                        selected: _category.id == c.id,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Goal Title',
                    hintText: 'e.g., Shop Stock Reserve, Tuition 2027',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Target Amount (XAF)',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Target Date', style: AwText.s(13, color: t.textMuted)),
                  subtitle: Text(
                    '${DateFormat('MMM d, yyyy').format(_targetDate)} ($_termMonths months)',
                    style: AwText.s(14, weight: FontWeight.w700, color: t.text),
                  ),
                  trailing: const Icon(LucideIcons.calendar),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _targetDate,
                      firstDate: DateTime.now().add(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
                    );
                    if (picked != null) setState(() => _targetDate = picked);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _recurringCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Recurring Contribution (XAF)',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final freq in ['daily', 'weekly', 'biweekly', 'monthly'])
                      ChoiceChip(
                        label: Text(freq[0].toUpperCase() + freq.substring(1)),
                        selected: _frequency == freq,
                        onSelected: (_) => setState(() => _frequency = freq),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _initialCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Optional Initial Deposit (XAF)',
                    helperText: 'Wallet balance: ${CurrencyFormatter.format(portal.wallet.availableBalance)}',
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Group / Collaborative Goal',
                      style: AwText.s(14, weight: FontWeight.w600, color: t.text)),
                  subtitle: Text('Invite members with shared withdrawal governance',
                      style: AwText.s(11, color: t.textMuted)),
                  value: _isGroup,
                  onChanged: (v) => setState(() => _isGroup = v),
                ),
                if (_isGroup) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _withdrawalPolicy,
                    decoration: const InputDecoration(labelText: 'Withdrawal Policy'),
                    items: const [
                      DropdownMenuItem(value: 'creator_only', child: Text('Creator Only')),
                      DropdownMenuItem(value: 'majority_vote', child: Text('Majority Vote')),
                      DropdownMenuItem(value: 'unanimous', child: Text('Unanimous Approval')),
                    ],
                    onChanged: (v) => setState(() => _withdrawalPolicy = v ?? 'creator_only'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              if (_titleCtrl.text.trim().length < 2) {
                setState(() => _error = 'Please enter a goal title.');
                return;
              }
              if (_targetAmt <= 0) {
                setState(() => _error = 'Please enter a valid target amount.');
                return;
              }
              setState(() {
                _error = null;
                _step = 1;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            child: const Text('Next: Select Savings Product'),
          ),
        ],

        // ---------------- STEP 2: SELECT LINKED SAVINGS PRODUCT ----------------
        if (_step == 1) ...[
          Text(
            'Choose the MFI savings product to link to "${_titleCtrl.text.trim()}"',
            style: AwText.s(13, color: t.textMuted),
          ),
          const SizedBox(height: 12),
          for (final sp in products) ...[
            Builder(builder: (_) {
              final selected = product.id == sp.id;
              final meetsMin = _initialAmt == 0 || _initialAmt >= sp.minOpeningDeposit;
              final meetsTerm = _termMonths >= sp.minTermMonths;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AwGlassCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => setState(() => _selectedProduct = sp),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: selected ? const Color(0xFF059669) : Colors.transparent,
                          width: 4,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.only(left: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(sp.name,
                                  style: AwText.s(15,
                                      weight: FontWeight.w700, color: t.text)),
                            ),
                            Text('${sp.annualInterestRate.toStringAsFixed(1)}% p.a.',
                                style: AwText.s(16,
                                    weight: FontWeight.w800,
                                    color: const Color(0xFF059669))),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${sp.typeName} · ${sp.compoundingFrequency.label} · ${sp.liquidityLabel}',
                          style: AwText.s(12, color: t.textMuted),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _CompatChip(
                              ok: meetsMin,
                              label: 'Min. ${CurrencyFormatter.format(sp.minOpeningDeposit)}',
                            ),
                            _CompatChip(
                              ok: meetsTerm,
                              label: sp.lockInMonths > 0
                                  ? 'Lock-in: ${sp.lockInMonths}M'
                                  : 'No Lock-in',
                            ),
                            if (selected)
                              const _CompatChip(ok: true, label: 'Selected'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 8),
          AwGlassCard(
            variant: GlassCardVariant.primary,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('LIVE SAVINGS PROJECTION ($_termMonths MONTHS)',
                    style: AwText.s(10,
                        weight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.8))),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Projected Maturity',
                        style: AwText.s(13, color: Colors.white)),
                    Text(CurrencyFormatter.format(projection.maturityBalance),
                        style: AwText.s(20,
                            weight: FontWeight.w900, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Principal: ${CurrencyFormatter.format(projection.totalPrincipal)}  ·  Interest: +${CurrencyFormatter.format(projection.totalInterest)}',
                  style: AwText.s(11, color: const Color(0xFF6EE7B7)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () {
              if (_initialAmt > 0 && _initialAmt < product.minOpeningDeposit) {
                setState(() => _error =
                    'Initial deposit must be at least ${CurrencyFormatter.format(product.minOpeningDeposit)} for ${product.name}.');
                return;
              }
              if (_initialAmt > portal.wallet.availableBalance) {
                setState(() => _error = 'Insufficient wallet balance for initial deposit.');
                return;
              }
              setState(() {
                _error = null;
                _step = 2;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            child: const Text('Next: Review Terms & Confirm'),
          ),
        ],

        // ---------------- STEP 3: REVIEW & CONFIRM ----------------
        if (_step == 2) ...[
          AwGlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Goal & Savings Summary',
                    style: AwText.s(16, weight: FontWeight.w700, color: t.text)),
                const Divider(),
                _SummaryRow('Goal Title', _titleCtrl.text.trim()),
                _SummaryRow('Category', _category.name),
                _SummaryRow('Target Amount', CurrencyFormatter.format(_targetAmt)),
                _SummaryRow('Target Date', DateFormat('MMM d, yyyy').format(_targetDate)),
                _SummaryRow('Recurring Plan',
                    '${CurrencyFormatter.format(_recurringAmt)} / $_frequency'),
                _SummaryRow('Initial Deposit', CurrencyFormatter.format(_initialAmt)),
                const Divider(),
                _SummaryRow('Linked Savings Product', product.name),
                _SummaryRow('Annual Interest Rate', '${product.annualInterestRate.toStringAsFixed(2)}% p.a.'),
                _SummaryRow('Early Withdrawal Fee', '${product.earlyWithdrawalPenaltyPct}%'),
                _SummaryRow('Est. Interest Earned',
                    '+${CurrencyFormatter.format(projection.totalInterest)}'),
                _SummaryRow('Projected Maturity',
                    CurrencyFormatter.format(projection.maturityBalance)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          CheckboxListTile(
            value: _acceptedTerms,
            onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
            title: Text(
              'I understand the lock-in and early withdrawal terms for ${product.name}.',
              style: AwText.s(12, color: t.text),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: !_acceptedTerms
                ? null
                : () {
                    ref.read(portalSnapshotProvider.notifier).createGoal(
                          title: _titleCtrl.text.trim(),
                          description: '',
                          category: _category,
                          savingsProduct: product,
                          targetAmount: _targetAmt,
                          targetDate: _targetDate,
                          initialDeposit: _initialAmt,
                          recurringAmount: _recurringAmt,
                          recurringFrequency: _frequency,
                          isGroupGoal: _isGroup,
                          withdrawalPolicy: _withdrawalPolicy,
                          voteApprovalThreshold: _voteThreshold,
                        );
                    setState(() => _step = 3);
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            child: const Text('Confirm & Create Goal'),
          ),
        ],
      ],
    );
  }
}

class _CompatChip extends StatelessWidget {
  final bool ok;
  final String label;
  const _CompatChip({required this.ok, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFD1FAE5) : const Color(0xFFFFE4E6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: AwText.s(10,
              weight: FontWeight.w700,
              color: ok ? const Color(0xFF047857) : const Color(0xFFBE123C))),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String k;
  final String v;
  const _SummaryRow(this.k, this.v);

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: AwText.s(12, color: t.textMuted)),
          Flexible(
            child: Text(v,
                textAlign: TextAlign.end,
                style: AwText.s(13, weight: FontWeight.w700, color: t.text)),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. GOAL DETAILS SCREEN (`/app/goals/:goalId`)
// =============================================================================
class GoalDetailsScreen extends ConsumerWidget {
  final String goalId;
  const GoalDetailsScreen({super.key, required this.goalId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final goal = portal.findGoal(goalId);
    if (goal == null) {
      return Center(
        child: ElevatedButton(
          onPressed: () => context.go('/app'),
          child: const Text('Back to Goals'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        Text(goal.title,
            style: AwText.s(22, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        AwGlassCard(
          variant: GlassCardVariant.primary,
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              AwProgressRing(
                value: goal.progressPct,
                size: 150,
                stroke: 12,
                label: Text('${goal.progressPct.round()}%',
                    style: AwText.s(30,
                        weight: FontWeight.w900, color: Colors.white)),
                sublabel: Text('COMPLETE',
                    style: AwText.s(10,
                        color: Colors.white.withValues(alpha: 0.75))),
              ),
              const SizedBox(height: 16),
              _HeroLine('Current Balance', CurrencyFormatter.format(goal.totalBalance)),
              _HeroLine('Principal Deposited', CurrencyFormatter.format(goal.currentPrincipal)),
              _HeroLine('Accrued Interest', '+${CurrencyFormatter.format(goal.accruedInterest)}'),
              if (goal.frozenAsCollateral > 0)
                _HeroLine('Loan Collateral Lock', CurrencyFormatter.format(goal.frozenAsCollateral)),
              _HeroLine('Target Amount', CurrencyFormatter.format(goal.targetAmount)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AwGlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: _GoalActionBtn(
                  icon: LucideIcons.arrowDown,
                  label: 'Deposit',
                  color: const Color(0xFF059669),
                  onTap: () => _showMoveSheet(context, ref, goal, isDeposit: true),
                ),
              ),
              Expanded(
                child: _GoalActionBtn(
                  icon: LucideIcons.arrowUp,
                  label: 'Withdraw',
                  color: const Color(0xFFDC2626),
                  onTap: () => _showMoveSheet(context, ref, goal, isDeposit: false),
                ),
              ),
              Expanded(
                child: _GoalActionBtn(
                  icon: LucideIcons.chartColumn,
                  label: 'Breakdown',
                  color: t.primary,
                  onTap: () => context.go('/app/goals/${goal.id}/savings'),
                ),
              ),
              Expanded(
                child: _GoalActionBtn(
                  icon: LucideIcons.target,
                  label: 'Plan',
                  color: const Color(0xFF0284C7),
                  onTap: () => context.go('/app/goals/${goal.id}/plan'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Linked Savings Product',
                  style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
              const SizedBox(height: 8),
              _SummaryRow('Product', goal.savingsProductName),
              _SummaryRow('Type', goal.savingsTypeName),
              _SummaryRow('Interest Rate', '${goal.annualInterestRate.toStringAsFixed(2)}% p.a.'),
              _SummaryRow(
                'Lock-in / Maturity',
                goal.maturityDate != null
                    ? DateFormat('MMM d, yyyy').format(goal.maturityDate!)
                    : 'Flexible (No Lock-in)',
              ),
              _SummaryRow('Recurring Plan',
                  '${CurrencyFormatter.format(goal.recurringAmount)} / ${goal.recurringFrequency}'),
            ],
          ),
        ),
        if (goal.transactions.isNotEmpty) ...[
          const SizedBox(height: 14),
          AwGlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recent Activity',
                    style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
                const SizedBox(height: 8),
                for (final tx in goal.transactions.take(8))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      tx.type == 'withdrawal'
                          ? LucideIcons.arrowUpRight
                          : LucideIcons.arrowDownLeft,
                      color: tx.type == 'withdrawal'
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF059669),
                    ),
                    title: Text(tx.note.isEmpty ? tx.type : tx.note,
                        style: AwText.s(13, weight: FontWeight.w600, color: t.text)),
                    subtitle: Text(DateFormat('MMM d, yyyy').format(tx.createdAt),
                        style: AwText.s(11, color: t.textMuted)),
                    trailing: Text(
                      '${tx.type == "withdrawal" ? "-" : "+"}${CurrencyFormatter.format(tx.amount)}',
                      style: AwText.s(13,
                          weight: FontWeight.w700,
                          color: tx.type == 'withdrawal'
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF059669)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _showMoveSheet(BuildContext context, WidgetRef ref, SavingsGoal goal,
      {required bool isDeposit}) {
    final ctrl = TextEditingController();
    final product = ref.read(portalSnapshotProvider).findSavingsProduct(goal.savingsProductId) ??
        kDefaultMfiSavingsProducts.first;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isDeposit ? 'Deposit to Goal' : 'Withdraw from Goal',
                style: AwText.s(18, weight: FontWeight.w700, color: ctx.aw.text)),
            const SizedBox(height: 6),
            Text(
              isDeposit
                  ? 'Single-currency Wallet: ${CurrencyFormatter.format(ref.read(portalSnapshotProvider).wallet.availableBalance)}'
                  : 'Unlocked available: ${CurrencyFormatter.format(goal.availableToWithdraw)}',
              style: AwText.s(12, color: ctx.aw.textMuted),
            ),
            if (!isDeposit && product.earlyWithdrawalPenaltyPct > 0 && goal.maturityDate != null && DateTime.now().isBefore(goal.maturityDate!))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Warning: Early withdrawal before maturity incurs a ${product.earlyWithdrawalPenaltyPct}% fee.',
                  style: AwText.s(11, weight: FontWeight.w600, color: const Color(0xFFB45309)),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount (XAF)'),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () {
                final amt = double.tryParse(ctrl.text.trim()) ?? 0;
                final err = isDeposit
                    ? ref.read(portalSnapshotProvider.notifier).depositToGoal(goal.id, amt)
                    : ref.read(portalSnapshotProvider.notifier).withdrawFromGoal(goal.id, amt);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(err ?? (isDeposit ? 'Deposit completed.' : 'Withdrawal completed.')),
                ));
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: isDeposit ? const Color(0xFF059669) : const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              child: Text(isDeposit ? 'Confirm Deposit' : 'Confirm Withdrawal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroLine extends StatelessWidget {
  final String label;
  final String value;
  const _HeroLine(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: AwText.s(12, color: Colors.white.withValues(alpha: 0.8))),
            Text(value,
                style: AwText.s(13, weight: FontWeight.w700, color: Colors.white)),
          ],
        ),
      );
}

class _GoalActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _GoalActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.14),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: 6),
          Text(label, style: AwText.s(11, weight: FontWeight.w600, color: t.text)),
        ],
      ),
    );
  }
}

// =============================================================================
// 4. GOAL SAVINGS BREAKDOWN & PLAN SCREENS
// =============================================================================
class GoalSavingsBreakdownScreen extends ConsumerWidget {
  final String goalId;
  const GoalSavingsBreakdownScreen({super.key, required this.goalId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final goal = portal.findGoal(goalId);
    if (goal == null) return const Center(child: Text('Goal not found'));
    final product = portal.findSavingsProduct(goal.savingsProductId) ??
        kDefaultMfiSavingsProducts.first;
    final projection = SavingsCompoundingEngine.project(
      initialDeposit: goal.totalBalance,
      recurringAmount: goal.recurringAmount,
      recurringFrequency: goal.recurringFrequency,
      product: product,
      termMonths: math.max(6, goal.monthsRemaining),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text('Savings Breakdown · ${goal.title}',
            style: AwText.s(18, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummaryRow('Total Balance', CurrencyFormatter.format(goal.totalBalance)),
              _SummaryRow('Principal Deposited', CurrencyFormatter.format(goal.currentPrincipal)),
              _SummaryRow('Interest Earned', '+${CurrencyFormatter.format(goal.accruedInterest)}'),
              _SummaryRow('Linked Product', '${goal.savingsProductName} (${goal.annualInterestRate}%)'),
              const SizedBox(height: 12),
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
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class GoalPlanScreen extends ConsumerWidget {
  final String goalId;
  const GoalPlanScreen({super.key, required this.goalId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final goal = portal.findGoal(goalId);
    if (goal == null) return const Center(child: Text('Goal not found'));
    final product = portal.findSavingsProduct(goal.savingsProductId) ??
        kDefaultMfiSavingsProducts.first;
    final proj = SavingsCompoundingEngine.project(
      initialDeposit: goal.totalBalance,
      recurringAmount: goal.recurringAmount,
      recurringFrequency: goal.recurringFrequency,
      product: product,
      termMonths: math.max(1, goal.monthsRemaining),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text('Savings Plan · ${goal.title}',
            style: AwText.s(18, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        AwGlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              _SummaryRow('Remaining Time', '${goal.monthsRemaining} months'),
              _SummaryRow('Scheduled Deposit',
                  '${CurrencyFormatter.format(goal.recurringAmount)} / ${goal.recurringFrequency}'),
              _SummaryRow('Projected Interest', '+${CurrencyFormatter.format(proj.totalInterest)}'),
              _SummaryRow('Projected Final Balance', CurrencyFormatter.format(proj.maturityBalance)),
              _SummaryRow('Target Amount', CurrencyFormatter.format(goal.targetAmount)),
            ],
          ),
        ),
      ],
    );
  }
}
