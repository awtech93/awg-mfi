import 'dart:math' as math;
import '../../../core/models/savings_product_item.dart';

class SavingsProjectionPoint {
  final int month;
  final double principalDeposited;
  final double interestEarned;
  final double totalBalance;

  const SavingsProjectionPoint({
    required this.month,
    required this.principalDeposited,
    required this.interestEarned,
    required this.totalBalance,
  });
}

class SavingsProjectionResult {
  final double totalPrincipal;
  final double totalInterest;
  final double maturityBalance;
  final double effectiveAnnualYieldPct;
  final List<SavingsProjectionPoint> schedule;

  const SavingsProjectionResult({
    required this.totalPrincipal,
    required this.totalInterest,
    required this.maturityBalance,
    required this.effectiveAnnualYieldPct,
    required this.schedule,
  });
}

class EarlyWithdrawalPreview {
  final bool isWithinLockIn;
  final bool allowed;
  final double penaltyPct;
  final double penaltyAmount;
  final double netPayout;

  const EarlyWithdrawalPreview({
    required this.isWithinLockIn,
    required this.allowed,
    required this.penaltyPct,
    required this.penaltyAmount,
    required this.netPayout,
  });
}

/// Deterministic MFI Savings Interest & Compounding Engine.
/// Replaces AWG's 5-asset investment portfolio & CAGR allocator.
class SavingsCompoundingEngine {
  static double contributionsPerMonth(String frequency) {
    switch (frequency.toLowerCase()) {
      case 'daily':
        return 30.0;
      case 'weekly':
        return 4.3333;
      case 'biweekly':
        return 2.1667;
      case 'monthly':
      default:
        return 1.0;
    }
  }

  static SavingsProjectionResult project({
    required double initialDeposit,
    required double recurringAmount,
    required String recurringFrequency,
    required SavingsProductItem product,
    required int termMonths,
  }) {
    final months = math.max(1, termMonths);
    final rate = math.max(0.0, product.annualInterestRate) / 100.0;
    final monthlyContrib =
        math.max(0.0, recurringAmount) * contributionsPerMonth(recurringFrequency);

    double balance = math.max(0.0, initialDeposit);
    double principal = balance;
    double accruedUncompounded = 0.0;

    final schedule = <SavingsProjectionPoint>[
      SavingsProjectionPoint(
        month: 0,
        principalDeposited: _r2(principal),
        interestEarned: 0,
        totalBalance: _r2(balance),
      ),
    ];

    for (int m = 1; m <= months; m++) {
      balance += monthlyContrib;
      principal += monthlyContrib;

      switch (product.compoundingFrequency) {
        case SavingsCompoundingFrequency.daily:
          final dailyRate = rate / 365.0;
          balance *= math.pow(1.0 + dailyRate, 30.4167).toDouble();
          break;
        case SavingsCompoundingFrequency.monthly:
          balance *= 1.0 + (rate / 12.0);
          break;
        case SavingsCompoundingFrequency.quarterly:
          accruedUncompounded += balance * (rate / 12.0);
          if (m % 3 == 0) {
            balance += accruedUncompounded;
            accruedUncompounded = 0.0;
          }
          break;
        case SavingsCompoundingFrequency.maturity:
          accruedUncompounded += balance * (rate / 12.0);
          if (m == months) {
            balance += accruedUncompounded;
            accruedUncompounded = 0.0;
          }
          break;
      }

      final totalNow = balance + accruedUncompounded;
      schedule.add(
        SavingsProjectionPoint(
          month: m,
          principalDeposited: _r2(principal),
          interestEarned: _r2(math.max(0.0, totalNow - principal)),
          totalBalance: _r2(totalNow),
        ),
      );
    }

    double effYield = product.annualInterestRate;
    switch (product.compoundingFrequency) {
      case SavingsCompoundingFrequency.daily:
        effYield = (math.pow(1.0 + rate / 365.0, 365) - 1.0) * 100.0;
        break;
      case SavingsCompoundingFrequency.monthly:
        effYield = (math.pow(1.0 + rate / 12.0, 12) - 1.0) * 100.0;
        break;
      case SavingsCompoundingFrequency.quarterly:
        effYield = (math.pow(1.0 + rate / 4.0, 4) - 1.0) * 100.0;
        break;
      case SavingsCompoundingFrequency.maturity:
        effYield = product.annualInterestRate;
        break;
    }

    final last = schedule.last;
    return SavingsProjectionResult(
      totalPrincipal: last.principalDeposited,
      totalInterest: last.interestEarned,
      maturityBalance: last.totalBalance,
      effectiveAnnualYieldPct: _r2(effYield),
      schedule: schedule,
    );
  }

  static EarlyWithdrawalPreview previewWithdrawal({
    required double requestedAmount,
    required SavingsProductItem product,
    DateTime? maturityDate,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final isWithinLockIn = product.lockInMonths > 0 &&
        maturityDate != null &&
        current.isBefore(maturityDate);

    if (!isWithinLockIn) {
      return EarlyWithdrawalPreview(
        isWithinLockIn: false,
        allowed: true,
        penaltyPct: 0,
        penaltyAmount: 0,
        netPayout: _r2(requestedAmount),
      );
    }

    if (!product.earlyWithdrawalAllowed) {
      return EarlyWithdrawalPreview(
        isWithinLockIn: true,
        allowed: false,
        penaltyPct: product.earlyWithdrawalPenaltyPct,
        penaltyAmount: 0,
        netPayout: 0,
      );
    }

    final penalty = _r2(requestedAmount * (product.earlyWithdrawalPenaltyPct / 100.0));
    return EarlyWithdrawalPreview(
      isWithinLockIn: true,
      allowed: true,
      penaltyPct: product.earlyWithdrawalPenaltyPct,
      penaltyAmount: penalty,
      netPayout: _r2(math.max(0.0, requestedAmount - penalty)),
    );
  }

  static String computeOnTrackStatus({
    required double currentBalance,
    required double targetAmount,
    required DateTime createdAt,
    required DateTime targetDate,
  }) {
    if (targetAmount <= 0 || currentBalance >= targetAmount) return 'on-track';
    final totalDays = math.max(1, targetDate.difference(createdAt).inDays);
    final elapsedDays = DateTime.now().difference(createdAt).inDays.clamp(0, totalDays);
    final expectedRatio = elapsedDays / totalDays;
    final actualRatio = currentBalance / targetAmount;
    if (elapsedDays < 14 || actualRatio >= expectedRatio * 0.85) return 'on-track';
    if (actualRatio >= expectedRatio * 0.60) return 'at-risk';
    return 'off-track';
  }

  static double _r2(double v) => (v * 100.0).roundToDouble() / 100.0;
}
