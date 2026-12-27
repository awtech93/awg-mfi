import 'package:flutter_test/flutter_test.dart';
import 'package:awg_mfi_collector_app/core/offline/collector_sync_queue.dart';
import 'package:awg_mfi_collector_app/core/providers/collector_provider.dart';
import 'package:awg_mfi_collector_app/core/receipt/esc_pos_receipt_builder.dart';

void main() {
  test('CollectorOfflineQueue deduplicates identical idempotency keys', () {
    final queue = CollectorOfflineQueue();
    queue.enqueue(
      idempotencyKey: 'uuid-123',
      clientUserId: 'c1',
      clientName: 'Amina Bello',
      clientCode: 'MFI-DLA-0001',
      targetType: 'GOAL',
      targetLabel: 'Tontine',
      amount: 5000,
      receiptNumber: 'DLA-01-1001',
    );
    queue.enqueue(
      idempotencyKey: 'uuid-123',
      clientUserId: 'c1',
      clientName: 'Amina Bello',
      clientCode: 'MFI-DLA-0001',
      targetType: 'GOAL',
      targetLabel: 'Tontine',
      amount: 5000,
      receiptNumber: 'DLA-01-1001',
    );
    expect(queue.items.length, 1);
    expect(queue.pendingCount, 1);
    expect(queue.markAllSynced(), 1);
    expect(queue.pendingCount, 0);
  });

  test('CollectorNotifier enforces daily cash-in-hand float ceiling', () {
    final notifier = CollectorNotifier();
    final client = notifier.state.clients.first;

    final err = notifier.recordCollection(
      client: client,
      targetType: 'WALLET',
      targetLabel: 'Wallet',
      amount: 1200000, // 485k + 1.2M > 1.5M limit
    );
    expect(err, isNotNull);
    expect(notifier.state.cashInHand, 485000);

    final ok = notifier.recordCollection(
      client: client,
      targetType: 'GOAL',
      targetLabel: client.defaultGoalName,
      amount: 15000,
    );
    expect(ok, isNull);
    expect(notifier.state.cashInHand, 500000);
  });

  test('EodDenominationCalculator computes accurate XAF totals & variance', () {
    final total = EodDenominationCalculator.total({10000: 10, 5000: 4, 1000: 5});
    expect(total, 125000);
    expect(EodDenominationCalculator.variance(expectedCash: 125000, declaredCash: 125000), 0);
    expect(EodDenominationCalculator.variance(expectedCash: 130000, declaredCash: 125000), -5000);
  });

  test('EscPosReceipt formats branch-aware thermal receipt', () {
    final receipt = EscPosReceipt(
      receiptNumber: 'DLA-01-1001',
      branchName: 'Douala Akwa Branch',
      branchCode: 'DLA-01',
      collectorCode: 'COL-DLA-01',
      collectorName: 'Jean-Baptiste Fotso',
      clientCode: 'MFI-DLA-0001',
      clientName: 'Amina Bello',
      targetLabel: 'Tontine',
      amount: 5000,
      capturedAt: DateTime(2026, 12, 27, 9, 30),
    );
    final text = receipt.toThermalText();
    expect(text, contains('ALPHA WOLF MFI'));
    expect(text, contains('DLA-01-1001'));
    expect(text, contains('5,000 FCFA'));
  });
}
