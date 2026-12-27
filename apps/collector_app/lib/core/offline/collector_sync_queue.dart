import 'package:uuid/uuid.dart';

enum SyncStatus { pending, synced, duplicate, rejected }

class QueuedCollection {
  final String idempotencyKey;
  final String clientUserId;
  final String clientName;
  final String clientCode;
  final String targetType; // WALLET | GOAL | LOAN
  final String targetLabel;
  final double amount;
  final String receiptNumber;
  final DateTime capturedAt;
  final SyncStatus status;
  final String? note;

  const QueuedCollection({
    required this.idempotencyKey,
    required this.clientUserId,
    required this.clientName,
    required this.clientCode,
    required this.targetType,
    required this.targetLabel,
    required this.amount,
    required this.receiptNumber,
    required this.capturedAt,
    this.status = SyncStatus.pending,
    this.note,
  });

  QueuedCollection copyWith({SyncStatus? status, String? note}) => QueuedCollection(
        idempotencyKey: idempotencyKey,
        clientUserId: clientUserId,
        clientName: clientName,
        clientCode: clientCode,
        targetType: targetType,
        targetLabel: targetLabel,
        amount: amount,
        receiptNumber: receiptNumber,
        capturedAt: capturedAt,
        status: status ?? this.status,
        note: note ?? this.note,
      );
}

/// Offline-first queue with UUID idempotency guarantees so collectors in
/// zero-connectivity markets never double-post collections when reconnecting.
class CollectorOfflineQueue {
  static const _uuid = Uuid();
  final List<QueuedCollection> _items = [];
  final Set<String> _seenKeys = {};

  List<QueuedCollection> get items => List.unmodifiable(_items);
  int get pendingCount => _items.where((e) => e.status == SyncStatus.pending).length;

  QueuedCollection enqueue({
    String? idempotencyKey,
    required String clientUserId,
    required String clientName,
    required String clientCode,
    required String targetType,
    required String targetLabel,
    required double amount,
    required String receiptNumber,
    DateTime? capturedAt,
  }) {
    final key = idempotencyKey ?? _uuid.v4();
    if (_seenKeys.contains(key)) {
      return _items.firstWhere((e) => e.idempotencyKey == key);
    }
    _seenKeys.add(key);
    final rec = QueuedCollection(
      idempotencyKey: key,
      clientUserId: clientUserId,
      clientName: clientName,
      clientCode: clientCode,
      targetType: targetType,
      targetLabel: targetLabel,
      amount: amount,
      receiptNumber: receiptNumber,
      capturedAt: capturedAt ?? DateTime.now(),
    );
    _items.insert(0, rec);
    return rec;
  }

  /// Marks all pending entries as synced (called after successful `POST /collector/sync`).
  int markAllSynced() {
    int count = 0;
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].status == SyncStatus.pending) {
        _items[i] = _items[i].copyWith(status: SyncStatus.synced);
        count++;
      }
    }
    return count;
  }
}

/// XAF bank-note/coin denomination breakdown helper for EOD branch vault handover.
class EodDenominationCalculator {
  static const List<int> xafNotesAndCoins = [10000, 5000, 2000, 1000, 500, 100, 50, 25];

  static double total(Map<int, int> counts) {
    double sum = 0;
    for (final entry in counts.entries) {
      if (entry.value > 0) sum += entry.key * entry.value;
    }
    return sum;
  }

  static double variance({required double expectedCash, required double declaredCash}) {
    return declaredCash - expectedCash;
  }
}
