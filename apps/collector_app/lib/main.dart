import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'core/offline/collector_sync_queue.dart';
import 'core/providers/collector_provider.dart';
import 'core/receipt/esc_pos_receipt_builder.dart';

const Color kPetrol = Color(0xFF0A4D64);
const Color kPetrolDark = Color(0xFF063242);

String _fmt(num v) => '${NumberFormat('#,##0', 'en_US').format(v)} FCFA';

void main() {
  runApp(const ProviderScope(child: AwgMfiCollectorApp()));
}

class AwgMfiCollectorApp extends StatelessWidget {
  const AwgMfiCollectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Alpha Wolf MFI Collector',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kPetrol),
        scaffoldBackgroundColor: const Color(0xFFF4F8FB),
      ),
      home: const CollectorShell(),
    );
  }
}

class CollectorShell extends ConsumerStatefulWidget {
  const CollectorShell({super.key});

  @override
  ConsumerState<CollectorShell> createState() => _CollectorShellState();
}

class _CollectorShellState extends ConsumerState<CollectorShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(collectorProvider);
    final screens = [
      const _HomeTab(),
      const _RoutesTab(),
      const _SyncQueueTab(),
      const _EodTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPetrol,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Daily Collector App', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text('${st.branchName} (${st.branchCode}) · ${st.zoneName}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          if (st.pendingSyncCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(
                label: Text('${st.pendingSyncCount} offline', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                backgroundColor: Colors.amber.shade100,
              ),
            ),
        ],
      ),
      body: screens[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(LucideIcons.layoutDashboard), label: 'Home'),
          NavigationDestination(icon: Icon(LucideIcons.users), label: 'Routes'),
          NavigationDestination(icon: Icon(LucideIcons.cloudUpload), label: 'Sync'),
          NavigationDestination(icon: Icon(LucideIcons.landmark), label: 'EOD Vault'),
        ],
      ),
    );
  }
}

class _HomeTab extends ConsumerWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(collectorProvider);
    final pct = (st.cashInHand / st.dailyFloatLimit).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(colors: [kPetrol, kPetrolDark]),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CASH-IN-HAND FLOAT (${st.collectorCode})',
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(_fmt(st.cashInHand),
                  style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: pct,
                minHeight: 8,
                borderRadius: BorderRadius.circular(99),
                backgroundColor: Colors.white24,
                color: pct > 0.85 ? Colors.amberAccent : const Color(0xFF34D399),
              ),
              const SizedBox(height: 6),
              Text('Remaining Limit: ${_fmt(st.remainingFloat)} / ${_fmt(st.dailyFloatLimit)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Assigned Clients', style: TextStyle(fontSize: 12, color: Colors.black54)),
                    Text('${st.clients.length}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Offline Pending', style: TextStyle(fontSize: 12, color: Colors.black54)),
                    Text('${st.pendingSyncCount}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RoutesTab extends ConsumerWidget {
  const _RoutesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(collectorProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Assigned Route Clients (Branch-Locked)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 10),
        for (final c in st.clients)
          Card(
            child: ListTile(
              leading: CircleAvatar(backgroundColor: kPetrol.withValues(alpha: 0.12), child: Text(c.fullName[0])),
              title: Text(c.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${c.clientCode} · ${c.defaultGoalName}\nDaily due: ${_fmt(c.dailyDue)}'),
              isThreeLine: true,
              trailing: ElevatedButton(
                onPressed: () => _openCollectSheet(context, ref, c),
                style: ElevatedButton.styleFrom(backgroundColor: kPetrol, foregroundColor: Colors.white),
                child: const Text('Collect'),
              ),
            ),
          ),
      ],
    );
  }

  void _openCollectSheet(BuildContext context, WidgetRef ref, RouteClient client) {
    final amtCtrl = TextEditingController(text: client.dailyDue.toStringAsFixed(0));
    String target = 'GOAL';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Collect Cash · ${client.fullName}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: target,
                decoration: const InputDecoration(labelText: 'Credit Target'),
                items: [
                  DropdownMenuItem(value: 'GOAL', child: Text('Goal: ${client.defaultGoalName}')),
                  const DropdownMenuItem(value: 'WALLET', child: Text('Single-Currency Wallet')),
                  const DropdownMenuItem(value: 'LOAN', child: Text('Active Loan Repayment')),
                ],
                onChanged: (v) => setSheet(() => target = v ?? 'GOAL'),
              ),
              const SizedBox(height: 10),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (FCFA)')),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  final err = ref.read(collectorProvider.notifier).recordCollection(
                        client: client,
                        targetType: target,
                        targetLabel: target == 'GOAL' ? client.defaultGoalName : target,
                        amount: amt,
                      );
                  Navigator.pop(ctx);
                  if (err != null) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                    return;
                  }
                  final st = ref.read(collectorProvider);
                  final receipt = EscPosReceipt(
                    receiptNumber: '${st.branchCode}-${st.receiptSeq - 1}',
                    branchName: st.branchName,
                    branchCode: st.branchCode,
                    collectorCode: st.collectorCode,
                    collectorName: st.fullName,
                    clientCode: client.clientCode,
                    clientName: client.fullName,
                    targetLabel: target == 'GOAL' ? client.defaultGoalName : target,
                    amount: amt,
                    capturedAt: DateTime.now(),
                  );
                  showDialog(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: const Text('Thermal Receipt Ready'),
                      content: SingleChildScrollView(
                        child: Text(receipt.toThermalText(), style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close')),
                      ],
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669), foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
                child: const Text('Record & Print Receipt'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncQueueTab extends ConsumerWidget {
  const _SyncQueueTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(collectorProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Offline Idempotent Queue', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ElevatedButton.icon(
              onPressed: st.pendingSyncCount == 0
                  ? null
                  : () {
                      final n = ref.read(collectorProvider.notifier).syncPending();
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Synced $n collection(s) to branch ledger.')));
                    },
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: const Text('Sync Now'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (st.queue.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No collections queued yet.')))),
        for (final item in st.queue)
          Card(
            child: ListTile(
              title: Text('${item.clientName} · ${_fmt(item.amount)}'),
              subtitle: Text('${item.receiptNumber} · ${item.targetLabel}'),
              trailing: Chip(label: Text(item.status.name.toUpperCase())),
            ),
          ),
      ],
    );
  }
}

class _EodTab extends ConsumerStatefulWidget {
  const _EodTab();

  @override
  ConsumerState<_EodTab> createState() => _EodTabState();
}

class _EodTabState extends ConsumerState<_EodTab> {
  final Map<int, int> _counts = {10000: 0, 5000: 0, 2000: 0, 1000: 0, 500: 0};

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(collectorProvider);
    final declared = EodDenominationCalculator.total(_counts);
    final diff = EodDenominationCalculator.variance(expectedCash: st.cashInHand, declaredCash: declared);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('End-of-Day Handover → ${st.branchCode} Vault', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Expected Cash-in-Hand'), Text(_fmt(st.cashInHand), style: const TextStyle(fontWeight: FontWeight.w800))]),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Declared Cash Count'), Text(_fmt(declared), style: const TextStyle(fontWeight: FontWeight.w800))]),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Variance'),
                  Text(_fmt(diff), style: TextStyle(fontWeight: FontWeight.w800, color: diff == 0 ? Colors.green : Colors.red)),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final note in [10000, 5000, 2000, 1000, 500])
          Card(
            child: ListTile(
              title: Text('${NumberFormat('#,##0').format(note)} FCFA Notes'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(onPressed: () => setState(() => _counts[note] = ((_counts[note] ?? 0) - 1).clamp(0, 9999)), icon: const Icon(Icons.remove_circle_outline)),
                  Text('${_counts[note] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  IconButton(onPressed: () => setState(() => _counts[note] = (_counts[note] ?? 0) + 1), icon: const Icon(Icons.add_circle_outline)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: st.eodSubmitted
              ? null
              : () {
                  ref.read(collectorProvider.notifier).submitEod();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('EOD handover submitted to ${st.branchCode} Branch Manager.')));
                },
          style: ElevatedButton.styleFrom(backgroundColor: kPetrol, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
          child: Text(st.eodSubmitted ? 'EOD Submitted (Awaiting Branch Verification)' : 'Submit EOD to Branch Vault'),
        ),
      ],
    );
  }
}
