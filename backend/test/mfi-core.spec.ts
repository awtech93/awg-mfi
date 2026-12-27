import { ForbiddenException, BadRequestException } from '@nestjs/common';
import {
  resolveAuthorizedBranchIds,
  assertCanAccessBranch,
} from '../src/common/guards/branch-scope.guard';
import {
  validateBalancedLegs,
  buildInterBranchCashLegs,
} from '../src/modules/ledger/ledger.service';
import {
  computeSavingsProjection,
  calculateEarlyWithdrawal,
} from '../src/common/math/savings-compounding';
import {
  resolveInitialLoanStatus,
  validateSavingsCollateralLtv,
} from '../src/modules/loans/loans.service';
import {
  checkFloatCeiling,
  computeEodVariance,
} from '../src/modules/collectors/collectors.service';
import { AuthUserPayload } from '../src/common/guards/jwt-auth.guard';

describe('AWG-MFI Multi-Branch Core Invariants', () => {
  const hqUser: AuthUserPayload = {
    sub: 'hq-1',
    email: 'hq@alphawolfmfi.local',
    userType: 'STAFF',
    scope: 'HQ',
    branchIds: ['*'],
    homeBranchId: 'branch-hq',
    permissions: ['*'],
  };

  const doualaAdmin: AuthUserPayload = {
    sub: 'dla-1',
    email: 'douala@alphawolfmfi.local',
    userType: 'STAFF',
    scope: 'BRANCH',
    branchIds: ['branch-dla'],
    homeBranchId: 'branch-dla',
    permissions: ['clients:read', 'loans:approve_branch'],
  };

  describe('BranchScopeGuard — HQ vs. Branch Isolation', () => {
    it('allows HQ consolidated (null filter) and drill-down into any branch', () => {
      expect(resolveAuthorizedBranchIds(hqUser)).toBeNull();
      expect(resolveAuthorizedBranchIds(hqUser, 'branch-dla')).toEqual(['branch-dla']);
      expect(resolveAuthorizedBranchIds(hqUser, 'branch-yde')).toEqual(['branch-yde']);
      expect(() => assertCanAccessBranch(hqUser, 'branch-yde')).not.toThrow();
    });

    it('locks Branch Admin to own branch and throws 403 on cross-branch access', () => {
      expect(resolveAuthorizedBranchIds(doualaAdmin)).toEqual(['branch-dla']);
      expect(resolveAuthorizedBranchIds(doualaAdmin, 'branch-dla')).toEqual(['branch-dla']);
      expect(() => resolveAuthorizedBranchIds(doualaAdmin, 'branch-yde')).toThrow(
        ForbiddenException,
      );
      expect(() => assertCanAccessBranch(doualaAdmin, 'branch-yde')).toThrow(
        ForbiddenException,
      );
    });
  });

  describe('Double-Entry Ledger & Inter-Branch Clearing', () => {
    it('accepts balanced journal entries and rejects unbalanced ones', () => {
      expect(
        validateBalancedLegs([
          { accountCode: '1001-DLA-VAULT', direction: 'DEBIT', amount: 50000 },
          { accountCode: '2000-CLIENT-CUSTODY', direction: 'CREDIT', amount: 50000 },
        ]),
      ).toEqual({ totalDebits: 50000, totalCredits: 50000 });

      expect(() =>
        validateBalancedLegs([
          { accountCode: '1001-DLA-VAULT', direction: 'DEBIT', amount: 50000 },
          { accountCode: '2000-CLIENT-CUSTODY', direction: 'CREDIT', amount: 45000 },
        ]),
      ).toThrow(BadRequestException);
    });

    it('creates direct 2-leg posting for same-branch cash deposit', () => {
      const legs = buildInterBranchCashLegs({
        originVaultCode: '1001-DLA-VAULT',
        homeCustodyCode: '2000-CLIENT-CUSTODY',
        amount: 25000,
        isDeposit: true,
        homeBranchId: 'branch-dla',
        originatingBranchId: 'branch-dla',
      });
      expect(legs).toHaveLength(2);
      expect(validateBalancedLegs(legs)).toEqual({ totalDebits: 25000, totalCredits: 25000 });
    });

    it('automatically routes cross-branch cash deposit through Inter-Branch Clearing', () => {
      const legs = buildInterBranchCashLegs({
        originVaultCode: '1002-YDE-VAULT',
        homeCustodyCode: '2000-CLIENT-CUSTODY',
        amount: 75000,
        isDeposit: true,
        homeBranchId: 'branch-dla',
        originatingBranchId: 'branch-yde',
      });
      expect(legs).toHaveLength(4);
      expect(legs.some((l) => l.accountCode === '1900-IB-CLEARING')).toBe(true);
      expect(validateBalancedLegs(legs)).toEqual({ totalDebits: 150000, totalCredits: 150000 });
    });
  });

  describe('SavingsCompoundingEngine & Early Withdrawal Penalty', () => {
    it('computes positive compounding interest for DAILY, MONTHLY, QUARTERLY, and MATURITY', () => {
      for (const freq of ['DAILY', 'MONTHLY', 'QUARTERLY', 'MATURITY'] as const) {
        const res = computeSavingsProjection({
          initialDeposit: 100000,
          recurringAmount: 25000,
          recurringFrequency: 'MONTHLY',
          annualInterestRatePct: 6.0,
          compoundingFrequency: freq,
          termMonths: 12,
        });
        expect(res.totalPrincipal).toBe(400000);
        expect(res.totalInterest).toBeGreaterThan(10000);
        expect(res.maturityBalance).toBeCloseTo(res.totalPrincipal + res.totalInterest, 2);
      }
    });

    it('applies early withdrawal penalty when inside lock-in and zero after maturity', () => {
      const futureMaturity = new Date(Date.now() + 90 * 86400000);
      const inside = calculateEarlyWithdrawal({
        requestedAmount: 100000,
        lockInMonths: 6,
        maturityDate: futureMaturity,
        earlyWithdrawalAllowed: true,
        earlyWithdrawalPenaltyPct: 2.5,
      });
      expect(inside.isWithinLockIn).toBe(true);
      expect(inside.penaltyAmount).toBe(2500);
      expect(inside.netPayout).toBe(97500);

      const pastMaturity = new Date(Date.now() - 86400000);
      const after = calculateEarlyWithdrawal({
        requestedAmount: 100000,
        lockInMonths: 6,
        maturityDate: pastMaturity,
        earlyWithdrawalAllowed: true,
        earlyWithdrawalPenaltyPct: 2.5,
      });
      expect(after.isWithinLockIn).toBe(false);
      expect(after.penaltyAmount).toBe(0);
      expect(after.netPayout).toBe(100000);
    });
  });

  describe('Loans — Branch Authority vs HQ Credit Committee & LTV', () => {
    it('routes loans within branch ceiling to PENDING_BRANCH and above to PENDING_HQ_COMMITTEE', () => {
      expect(
        resolveInitialLoanStatus({ loanAmount: 1500000, branchLoanApprovalLimit: 2000000 }),
      ).toBe('PENDING_BRANCH');
      expect(
        resolveInitialLoanStatus({ loanAmount: 2500000, branchLoanApprovalLimit: 2000000 }),
      ).toBe('PENDING_HQ_COMMITTEE');
    });

    it('enforces savings-backed LTV ceiling minus existing active loans', () => {
      const ok = validateSavingsCollateralLtv({
        requestedAmount: 500000,
        collateralBalance: 1000000,
        existingOutstanding: 200000,
        maxLtvPct: 80,
      });
      expect(ok.maxBorrowable).toBe(600000);
      expect(ok.allowed).toBe(true);

      const denied = validateSavingsCollateralLtv({
        requestedAmount: 700000,
        collateralBalance: 1000000,
        existingOutstanding: 200000,
        maxLtvPct: 80,
      });
      expect(denied.allowed).toBe(false);
    });
  });

  describe('Daily Collector — Float Cap & EOD Variance', () => {
    it('blocks field collections exceeding daily cash-in-hand limit', () => {
      expect(
        checkFloatCeiling({
          dailyFloatLimit: 1000000,
          currentCashInHand: 850000,
          collectionAmount: 150000,
        }),
      ).toEqual({ allowed: true, remainingAfter: 0 });

      expect(
        checkFloatCeiling({
          dailyFloatLimit: 1000000,
          currentCashInHand: 900000,
          collectionAmount: 150000,
        }).allowed,
      ).toBe(false);
    });

    it('flags exact EOD variance when counted cash differs from system expected cash', () => {
      expect(computeEodVariance({ expectedCash: 450000, countedCash: 450000 })).toEqual({
        variance: 0,
        status: 'VERIFIED',
      });
      expect(computeEodVariance({ expectedCash: 450000, countedCash: 445000 })).toEqual({
        variance: -5000,
        status: 'VARIANCE_FLAGGED',
      });
    });
  });
});
