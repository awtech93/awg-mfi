import { BadRequestException, Injectable } from '@nestjs/common';
import { PostingDirection } from '@prisma/client';
import { PrismaService } from '../../common/prisma.service';
import { round2 } from '../../common/math/savings-compounding';
import { v4 as uuid } from 'uuid';

export interface LedgerLeg {
  accountCode: string;
  direction: 'DEBIT' | 'CREDIT';
  amount: number;
}

export interface BalancedJournalInput {
  reference?: string;
  idempotencyKey?: string;
  description: string;
  homeBranchId?: string | null;
  originatingBranchId?: string | null;
  createdBy?: string | null;
  legs: LedgerLeg[];
}

export function validateBalancedLegs(legs: LedgerLeg[]): {
  totalDebits: number;
  totalCredits: number;
} {
  if (!legs || legs.length < 2) {
    throw new BadRequestException('A double-entry journal requires at least 2 legs.');
  }

  let totalDebits = 0;
  let totalCredits = 0;
  for (const leg of legs) {
    if (!Number.isFinite(leg.amount) || leg.amount <= 0) {
      throw new BadRequestException(`Invalid ledger posting amount for ${leg.accountCode}.`);
    }
    if (leg.direction === 'DEBIT') {
      totalDebits += leg.amount;
    } else {
      totalCredits += leg.amount;
    }
  }

  totalDebits = round2(totalDebits);
  totalCredits = round2(totalCredits);
  if (Math.abs(totalDebits - totalCredits) > 0.005) {
    throw new BadRequestException(
      `Unbalanced double-entry journal: debits (${totalDebits}) !== credits (${totalCredits}).`,
    );
  }
  return { totalDebits, totalCredits };
}

/**
 * Expands a cross-branch cash movement so both branches' ledgers remain balanced
 * through the Inter-Branch Clearing Account (`1900-IB-CLEARING`).
 */
export function buildInterBranchCashLegs(params: {
  originVaultCode: string;
  homeCustodyCode: string;
  clearingCode?: string;
  amount: number;
  isDeposit: boolean;
  homeBranchId: string;
  originatingBranchId: string;
}): LedgerLeg[] {
  const clearing = params.clearingCode ?? '1900-IB-CLEARING';
  const amt = round2(params.amount);
  const isCrossBranch = params.homeBranchId !== params.originatingBranchId;

  if (!isCrossBranch) {
    return params.isDeposit
      ? [
          { accountCode: params.originVaultCode, direction: 'DEBIT', amount: amt },
          { accountCode: params.homeCustodyCode, direction: 'CREDIT', amount: amt },
        ]
      : [
          { accountCode: params.homeCustodyCode, direction: 'DEBIT', amount: amt },
          { accountCode: params.originVaultCode, direction: 'CREDIT', amount: amt },
        ];
  }

  return params.isDeposit
    ? [
        { accountCode: params.originVaultCode, direction: 'DEBIT', amount: amt },
        { accountCode: clearing, direction: 'CREDIT', amount: amt },
        { accountCode: clearing, direction: 'DEBIT', amount: amt },
        { accountCode: params.homeCustodyCode, direction: 'CREDIT', amount: amt },
      ]
    : [
        { accountCode: params.homeCustodyCode, direction: 'DEBIT', amount: amt },
        { accountCode: clearing, direction: 'CREDIT', amount: amt },
        { accountCode: clearing, direction: 'DEBIT', amount: amt },
        { accountCode: params.originVaultCode, direction: 'CREDIT', amount: amt },
      ];
}

@Injectable()
export class LedgerService {
  constructor(private readonly prisma: PrismaService) {}

  async postBalancedEntry(input: BalancedJournalInput) {
    validateBalancedLegs(input.legs);

    if (input.idempotencyKey) {
      const existing = await this.prisma.ledgerJournalEntry.findUnique({
        where: { idempotencyKey: input.idempotencyKey },
        include: { postings: true },
      });
      if (existing) return existing;
    }

    const reference = input.reference ?? `JRN-${Date.now()}-${uuid().slice(0, 8).toUpperCase()}`;

    return this.prisma.$transaction(async (tx) => {
      const entry = await tx.ledgerJournalEntry.create({
        data: {
          reference,
          idempotencyKey: input.idempotencyKey,
          description: input.description,
          homeBranchId: input.homeBranchId ?? null,
          originatingBranchId: input.originatingBranchId ?? null,
          createdBy: input.createdBy ?? null,
        },
      });

      for (const leg of input.legs) {
        const account = await tx.ledgerAccount.findUnique({
          where: { code: leg.accountCode },
        });
        if (!account) {
          throw new BadRequestException(`Ledger account not found: ${leg.accountCode}`);
        }

        await tx.ledgerPosting.create({
          data: {
            journalEntryId: entry.id,
            accountId: account.id,
            direction: leg.direction as PostingDirection,
            amount: leg.amount,
          },
        });

        const delta = leg.direction === 'DEBIT' ? leg.amount : -leg.amount;
        await tx.ledgerAccount.update({
          where: { id: account.id },
          data: { balance: { increment: delta } },
        });
      }

      return tx.ledgerJournalEntry.findUnique({
        where: { id: entry.id },
        include: { postings: { include: { account: true } } },
      });
    });
  }

  async getTrialBalance(branchIds: string[] | null) {
    const accounts = await this.prisma.ledgerAccount.findMany({
      where: branchIds ? { OR: [{ branchId: { in: branchIds } }, { branchId: null }] } : undefined,
      include: { branch: { select: { id: true, code: true, name: true } } },
      orderBy: { code: 'asc' },
    });
    return accounts;
  }
}
