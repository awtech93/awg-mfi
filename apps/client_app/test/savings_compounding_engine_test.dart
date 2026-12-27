import 'package:flutter_test/flutter_test.dart';
import 'package:awg_mfi_client_portal/core/models/savings_product_item.dart';
import 'package:awg_mfi_client_portal/features/goals/domain/savings_compounding_engine.dart';

void main() {
  group('SavingsCompoundingEngine', () {
    test('projects positive interest across all MFI compounding modes', () {
      for (final mode in SavingsCompoundingFrequency.values) {
        final product = SavingsProductItem(
          id: 'p-${mode.name}',
          code: 'SAV',
          name: 'Test ${mode.label}',
          description: '',
          typeSlug: 'goal-savings',
          typeName: 'Goal Savings',
          annualInterestRate: 6.0,
          compoundingFrequency: mode,
        );
        final res = SavingsCompoundingEngine.project(
          initialDeposit: 100000,
          recurringAmount: 20000,
          recurringFrequency: 'monthly',
          product: product,
          termMonths: 12,
        );
        expect(res.totalPrincipal, 340000);
        expect(res.totalInterest, greaterThan(8000));
        expect(res.maturityBalance, closeTo(res.totalPrincipal + res.totalInterest, 0.05));
      }
    });

    test('computes early withdrawal penalty inside lock-in and zero after maturity', () {
      const dat = SavingsProductItem(
        id: 'dat',
        code: 'SAV-DAT',
        name: 'Term Deposit',
        description: '',
        typeSlug: 'term-deposit',
        typeName: 'Term Deposit',
        annualInterestRate: 7.0,
        lockInMonths: 6,
        earlyWithdrawalAllowed: true,
        earlyWithdrawalPenaltyPct: 2.5,
      );

      final early = SavingsCompoundingEngine.previewWithdrawal(
        requestedAmount: 200000,
        product: dat,
        maturityDate: DateTime.now().add(const Duration(days: 60)),
      );
      expect(early.isWithinLockIn, isTrue);
      expect(early.penaltyAmount, 5000);
      expect(early.netPayout, 195000);

      final matured = SavingsCompoundingEngine.previewWithdrawal(
        requestedAmount: 200000,
        product: dat,
        maturityDate: DateTime.now().subtract(const Duration(days: 5)),
      );
      expect(matured.isWithinLockIn, isFalse);
      expect(matured.penaltyAmount, 0);
      expect(matured.netPayout, 200000);
    });
  });
}
