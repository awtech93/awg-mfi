import '../../../core/l10n/app_strings.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/providers/portal_data_provider.dart';
import '../../../core/utils/currency_formatter.dart';
import 'widgets/glowing_orb_widget.dart';

class AdvisorScreen extends ConsumerStatefulWidget {
  final bool isDrawerMode;
  const AdvisorScreen({super.key, this.isDrawerMode = false});

  @override
  ConsumerState<AdvisorScreen> createState() => _AdvisorScreenState();
}

class _AdvisorScreenState extends ConsumerState<AdvisorScreen> {
  final _ctrl = TextEditingController();
  final List<(bool isUser, String text)> _messages = [];

  void _send(String prompt) {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;
    _ctrl.clear();
    final portal = ref.read(portalSnapshotProvider);
    final total = portal.totalGoalSavings;
    final lower = trimmed.toLowerCase();
    final String reply;
    if (lower.contains('loan') || lower.contains('borrow')) {
      reply =
          'With ${CurrencyFormatter.format(total)} across your savings goals, you could qualify for up to ${CurrencyFormatter.format(total * 0.8)} via our Savings Goal-Backed Loan (80% LTV) without breaking your deposit interest.';
    } else if (lower.contains('product') || lower.contains('rate')) {
      reply =
          'Top MFI savings products: Term Deposit (DAT) 7.0% p.a., Contractual Goal Savings 5.5% p.a., Daily Micro-Savings (Tontine) 4.5% p.a., and Flexible Everyday Savings 3.5% p.a. Tap "Create Goal" to link one directly.';
    } else {
      reply =
          'Hello ${portal.profile.firstName}! You have ${portal.goals.length} active goals totaling ${CurrencyFormatter.format(total)}. Ask me about choosing the best savings product, projected interest, or savings-backed loans.';
    }
    setState(() {
      _messages.add((true, trimmed));
      _messages.add((false, reply));
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final name = ref.watch(portalSnapshotProvider).profile.firstName;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        title: const Text('Tim AI Advisor V4.0'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => widget.isDrawerMode ? Navigator.pop(context) : context.go('/app'),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const GlowingOrbWidget(size: 86),
                          const SizedBox(height: 16),
                          Text('Hello, $name 👋', style: AwText.s(22, weight: FontWeight.w800, color: t.text)),
                          const SizedBox(height: 6),
                          Text('Ask me about MFI savings products, goal interest projections, loans, or insurance.',
                              textAlign: TextAlign.center, style: AwText.s(13, color: t.textMuted)),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              ActionChip(label: const Text('Compare savings rates'), onPressed: () => _send('Compare savings product rates')),
                              ActionChip(label: const Text('Check loan limit'), onPressed: () => _send('How much can I borrow as a loan?')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i];
                      return Align(
                        alignment: m.$1 ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          constraints: const BoxConstraints(maxWidth: 320),
                          decoration: BoxDecoration(
                            color: m.$1 ? t.primary : t.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: m.$1 ? null : Border.all(color: t.border),
                          ),
                          child: Text(m.$2, style: AwText.s(13, color: m.$1 ? Colors.white : t.text)),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: _send,
                      decoration: const InputDecoration(hintText: 'Ask Tim about savings, loans...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _send(_ctrl.text),
                    icon: const Icon(LucideIcons.send, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
