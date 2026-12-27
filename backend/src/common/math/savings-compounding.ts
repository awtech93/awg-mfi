export type CompoundingFrequency = 'DAILY' | 'MONTHLY' | 'QUARTERLY' | 'MATURITY';

export interface SavingsProjectionInput {
  initialDeposit: number;
  recurringAmount: number;
  recurringFrequency: 'DAILY' | 'WEEKLY' | 'BIWEEKLY' | 'MONTHLY';
  annualInterestRatePct: number;
  compoundingFrequency: CompoundingFrequency;
  termMonths: number;
}

export interface SavingsProjectionPoint {
  month: number;
  principalDeposited: number;
  interestEarned: number;
  totalBalance: number;
}

export interface SavingsProjectionResult {
  totalPrincipal: number;
  totalInterest: number;
  maturityBalance: number;
  effectiveAnnualYieldPct: number;
  schedule: SavingsProjectionPoint[];
}

export function contributionsPerMonth(
  frequency: 'DAILY' | 'WEEKLY' | 'BIWEEKLY' | 'MONTHLY',
): number {
  switch (frequency) {
    case 'DAILY':
      return 30;
    case 'WEEKLY':
      return 4.3333;
    case 'BIWEEKLY':
      return 2.1667;
    case 'MONTHLY':
    default:
      return 1;
  }
}

export function computeSavingsProjection(
  input: SavingsProjectionInput,
): SavingsProjectionResult {
  const months = Math.max(1, Math.round(input.termMonths));
  const rate = Math.max(0, input.annualInterestRatePct) / 100;
  const monthlyContribution =
    Math.max(0, input.recurringAmount) * contributionsPerMonth(input.recurringFrequency);

  let balance = Math.max(0, input.initialDeposit);
  let principal = balance;
  let accruedUncompounded = 0;

  const schedule: SavingsProjectionPoint[] = [
    {
      month: 0,
      principalDeposited: round2(principal),
      interestEarned: 0,
      totalBalance: round2(balance),
    },
  ];

  for (let m = 1; m <= months; m++) {
    balance += monthlyContribution;
    principal += monthlyContribution;

    if (input.compoundingFrequency === 'DAILY') {
      const dailyRate = rate / 365;
      const factor = Math.pow(1 + dailyRate, 30.4167);
      balance *= factor;
    } else if (input.compoundingFrequency === 'MONTHLY') {
      const monthlyRate = rate / 12;
      balance *= 1 + monthlyRate;
    } else if (input.compoundingFrequency === 'QUARTERLY') {
      accruedUncompounded += balance * (rate / 12);
      if (m % 3 === 0) {
        balance += accruedUncompounded;
        accruedUncompounded = 0;
      }
    } else {
      // MATURITY: simple accrual paid out/capitalized at end of term
      accruedUncompounded += balance * (rate / 12);
      if (m === months) {
        balance += accruedUncompounded;
        accruedUncompounded = 0;
      }
    }

    const totalNow = balance + accruedUncompounded;
    schedule.push({
      month: m,
      principalDeposited: round2(principal),
      interestEarned: round2(Math.max(0, totalNow - principal)),
      totalBalance: round2(totalNow),
    });
  }

  const last = schedule[schedule.length - 1];
  let effectiveAnnualYieldPct = input.annualInterestRatePct;
  if (input.compoundingFrequency === 'DAILY') {
    effectiveAnnualYieldPct = (Math.pow(1 + rate / 365, 365) - 1) * 100;
  } else if (input.compoundingFrequency === 'MONTHLY') {
    effectiveAnnualYieldPct = (Math.pow(1 + rate / 12, 12) - 1) * 100;
  } else if (input.compoundingFrequency === 'QUARTERLY') {
    effectiveAnnualYieldPct = (Math.pow(1 + rate / 4, 4) - 1) * 100;
  }

  return {
    totalPrincipal: last.principalDeposited,
    totalInterest: last.interestEarned,
    maturityBalance: last.totalBalance,
    effectiveAnnualYieldPct: round2(effectiveAnnualYieldPct),
    schedule,
  };
}

export interface EarlyWithdrawalCalculation {
  isWithinLockIn: boolean;
  penaltyPct: number;
  penaltyAmount: number;
  netPayout: number;
}

export function calculateEarlyWithdrawal(params: {
  requestedAmount: number;
  lockInMonths: number;
  maturityDate: Date | null;
  earlyWithdrawalAllowed: boolean;
  earlyWithdrawalPenaltyPct: number;
  now?: Date;
}): EarlyWithdrawalCalculation {
  const now = params.now ?? new Date();
  const isWithinLockIn =
    params.lockInMonths > 0 &&
    params.maturityDate != null &&
    now.getTime() < params.maturityDate.getTime();

  if (!isWithinLockIn) {
    return {
      isWithinLockIn: false,
      penaltyPct: 0,
      penaltyAmount: 0,
      netPayout: round2(params.requestedAmount),
    };
  }

  if (!params.earlyWithdrawalAllowed) {
    throw new Error('Early withdrawal is not permitted before maturity for this savings product.');
  }

  const penaltyPct = Math.max(0, params.earlyWithdrawalPenaltyPct);
  const penaltyAmount = round2(params.requestedAmount * (penaltyPct / 100));
  return {
    isWithinLockIn: true,
    penaltyPct,
    penaltyAmount,
    netPayout: round2(Math.max(0, params.requestedAmount - penaltyAmount)),
  };
}

export function round2(val: number): number {
  return Math.round((val + Number.EPSILON) * 100) / 100;
}
