import '../../../core/l10n/app_strings.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/config/app_branding.dart';
import '../../../core/providers/portal_data_provider.dart';
import '../../../core/utils/currency_formatter.dart';

/// Single-Currency MFI Wallet Screen.
/// - ZERO multi-currency carousel & ZERO FX Convert button.
/// - Adds **My Client QR Code** for instant Daily Collector / Branch Teller scanning.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final portal = ref.watch(portalSnapshotProvider);
    final wallet = portal.wallet;
    final ccy = MfiPartnerBranding.active.currency;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        AwGlassCard(
          variant: GlassCardVariant.primary,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('WALLET BALANCE ($ccy)',
                      style: AwText.s(11,
                          weight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.85))),
                  GestureDetector(
                    onTap: () => _showClientQr(context, portal),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.qrCode, size: 14, color: Colors.white),
                          const SizedBox(width: 5),
                          Text('My QR',
                              style: AwText.s(11,
                                  weight: FontWeight.w700, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Available Balance',
                  style: AwText.s(11, color: Colors.white.withValues(alpha: 0.8))),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(CurrencyFormatter.format(wallet.availableBalance),
                    style: AwText.s(34,
                        weight: FontWeight.w900, color: Colors.white)),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showWalletAction(context, ref, isDeposit: true),
                      icon: const Icon(LucideIcons.arrowDown, size: 16),
                      label: const Text('Deposit'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: t.primary,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showWalletAction(context, ref, isDeposit: false),
                      icon: const Icon(LucideIcons.arrowUp, size: 16),
                      label: const Text('Withdraw'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.75)),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('Recent Transactions',
            style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
        const SizedBox(height: 10),
        for (final tx in portal.walletTransactions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AwGlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: (tx.isCredit
                            ? const Color(0xFF059669)
                            : const Color(0xFFDC2626))
                        .withValues(alpha: 0.14),
                    child: Icon(
                      tx.isCredit
                          ? LucideIcons.arrowDownLeft
                          : LucideIcons.arrowUpRight,
                      size: 18,
                      color: tx.isCredit
                          ? const Color(0xFF059669)
                          : const Color(0xFFDC2626),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tx.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AwText.s(13,
                                weight: FontWeight.w600, color: t.text)),
                        Text(
                          '${tx.channel} · ${DateFormat('MMM d, HH:mm').format(tx.createdAt)}',
                          style: AwText.s(11, color: t.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${tx.isCredit ? "+" : "-"}${CurrencyFormatter.format(tx.amount)}',
                    style: AwText.s(13,
                        weight: FontWeight.w700,
                        color: tx.isCredit
                            ? const Color(0xFF059669)
                            : const Color(0xFFDC2626)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _showClientQr(BuildContext context, PortalSnapshotState portal) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('My MFI Client QR'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(
              data: portal.wallet.qrPayload.isNotEmpty
                  ? portal.wallet.qrPayload
                  : portal.profile.clientCode,
              size: 190,
            ),
            const SizedBox(height: 10),
            Text(portal.profile.clientCode,
                style: AwText.s(15, weight: FontWeight.w800, color: ctx.aw.text)),
            Text(portal.profile.homeBranch.name,
                style: AwText.s(12, color: ctx.aw.textMuted)),
            const SizedBox(height: 6),
            Text('Show this code to your Daily Collector or Branch Teller.',
                textAlign: TextAlign.center,
                style: AwText.s(11, color: ctx.aw.textMuted)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showWalletAction(BuildContext context, WidgetRef ref,
      {required bool isDeposit}) {
    final amtCtrl = TextEditingController();
    String channel = 'MTN Mobile Money';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isDeposit ? 'Deposit Funds (XAF)' : 'Withdraw Funds (XAF)',
                  style: AwText.s(18, weight: FontWeight.w700, color: ctx.aw.text)),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount (XAF)'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: channel,
                decoration: const InputDecoration(labelText: 'Channel'),
                items: const [
                  DropdownMenuItem(value: 'MTN Mobile Money', child: Text('MTN Mobile Money')),
                  DropdownMenuItem(value: 'Orange Money', child: Text('Orange Money')),
                  DropdownMenuItem(value: 'Branch Counter Cash', child: Text('Branch Counter Cash')),
                ],
                onChanged: (v) => setSheet(() => channel = v ?? channel),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0) return;
                  String? err;
                  if (isDeposit) {
                    ref.read(portalSnapshotProvider.notifier).walletDeposit(amt, channel);
                  } else {
                    err = ref.read(portalSnapshotProvider.notifier).walletWithdraw(amt, channel);
                  }
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(err ?? (isDeposit ? 'Deposit recorded.' : 'Withdrawal submitted.')),
                  ));
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: ctx.aw.primary,
                  foregroundColor: Colors.white,
                ),
                child: Text(isDeposit ? 'Confirm Deposit' : 'Confirm Withdrawal'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
