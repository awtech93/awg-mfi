import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../offline/collector_sync_queue.dart';

class RouteClient {
  final String id;
  final String clientCode;
  final String fullName;
  final String phone;
  final String zone;
  final double dailyDue;
  final String defaultGoalName;

  const RouteClient({
    required this.id,
    required this.clientCode,
    required this.fullName,
    required this.phone,
    required this.zone,
    required this.dailyDue,
    required this.defaultGoalName,
  });
}

class CollectorState {
  final String collectorCode;
  final String fullName;
  final String branchId;
  final String branchCode;
  final String branchName;
  final String zoneName;
  final double dailyFloatLimit;
  final double cashInHand;
  final bool isLocked;
  final bool eodSubmitted;
  final int receiptSeq;
  final List<RouteClient> clients;
  final List<QueuedCollection> queue;

  const CollectorState({
    required this.collectorCode,
    required this.fullName,
    required this.branchId,
    required this.branchCode,
    required this.branchName,
    required this.zoneName,
    required this.dailyFloatLimit,
    required this.cashInHand,
    this.isLocked = false,
    this.eodSubmitted = false,
    this.receiptSeq = 1001,
    required this.clients,
    this.queue = const [],
  });

  double get remainingFloat => (dailyFloatLimit - cashInHand).clamp(0, dailyFloatLimit);
  int get pendingSyncCount => queue.where((q) => q.status == SyncStatus.pending).length;

  CollectorState copyWith({
    double? cashInHand,
    bool? eodSubmitted,
    int? receiptSeq,
    List<QueuedCollection>? queue,
    List<RouteClient>? clients,
  }) =>
      CollectorState(
        collectorCode: collectorCode,
        fullName: fullName,
        branchId: branchId,
        branchCode: branchCode,
        branchName: branchName,
        zoneName: zoneName,
        dailyFloatLimit: dailyFloatLimit,
        cashInHand: cashInHand ?? this.cashInHand,
        isLocked: isLocked,
        eodSubmitted: eodSubmitted ?? this.eodSubmitted,
        receiptSeq: receiptSeq ?? this.receiptSeq,
        clients: clients ?? this.clients,
        queue: queue ?? this.queue,
      );
}

class CollectorNotifier extends StateNotifier<CollectorState> {
  final CollectorOfflineQueue _offlineQueue = CollectorOfflineQueue();

  CollectorNotifier()
      : super(
          const CollectorState(
            collectorCode: 'COL-DLA-01',
            fullName: 'Jean-Baptiste Fotso',
            branchId: 'branch-dla',
            branchCode: 'DLA-01',
            branchName: 'Douala Akwa Branch',
            zoneName: 'Akwa Market North',
            dailyFloatLimit: 1500000,
            cashInHand: 485000,
            clients: [
              RouteClient(
                id: 'c1',
                clientCode: 'MFI-DLA-0001',
                fullName: 'Amina Bello',
                phone: '+237 677 11 22 33',
                zone: 'Akwa Market North',
                dailyDue: 5000,
                defaultGoalName: 'Market Shop Expansion (Tontine)',
              ),
              RouteClient(
                id: 'c2',
                clientCode: 'MFI-DLA-0002',
                fullName: 'Eric Kamdem',
                phone: '+237 699 44 12 88',
                zone: 'Akwa Market North',
                dailyDue: 10000,
                defaultGoalName: 'Equipment Savings Goal',
              ),
              RouteClient(
                id: 'c5',
                clientCode: 'MFI-DLA-0014',
                fullName: 'Beatrice Ndongo',
                phone: '+237 670 81 24 09',
                zone: 'Akwa Market North',
                dailyDue: 3000,
                defaultGoalName: 'School Fees Reserve',
              ),
            ],
          ),
        );

  String? recordCollection({
    required RouteClient client,
    required String targetType,
    required String targetLabel,
    required double amount,
  }) {
    if (state.isLocked) {
      return 'Account locked pending prior-day EOD reconciliation.';
    }
    if (amount <= 0) return 'Enter a valid cash amount.';
    if (state.cashInHand + amount > state.dailyFloatLimit) {
      return 'Exceeds daily float limit (${state.dailyFloatLimit.toStringAsFixed(0)} FCFA). Hand over cash at ${state.branchCode}.';
    }
    final receiptNo = '${state.branchCode}-${state.receiptSeq}';
    _offlineQueue.enqueue(
      clientUserId: client.id,
      clientName: client.fullName,
      clientCode: client.clientCode,
      targetType: targetType,
      targetLabel: targetLabel,
      amount: amount,
      receiptNumber: receiptNo,
    );
    state = state.copyWith(
      cashInHand: state.cashInHand + amount,
      receiptSeq: state.receiptSeq + 1,
      queue: _offlineQueue.items,
    );
    return null;
  }

  int syncPending() {
    final synced = _offlineQueue.markAllSynced();
    state = state.copyWith(queue: _offlineQueue.items);
    return synced;
  }

  void submitEod() {
    state = state.copyWith(eodSubmitted: true);
  }
}

final collectorProvider = StateNotifierProvider<CollectorNotifier, CollectorState>(
  (ref) => CollectorNotifier(),
);
