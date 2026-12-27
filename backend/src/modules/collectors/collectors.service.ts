import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { assertCanAccessBranch, resolveAuthorizedBranchIds } from '../../common/guards/branch-scope.guard';
import { round2 } from '../../common/math/savings-compounding';

export interface OfflineCollectionItem {
  idempotencyKey: string;
  clientUserId: string;
  targetType: 'WALLET' | 'GOAL' | 'LOAN';
  targetId?: string;
  amount: number;
  receiptNumber: string;
  capturedAt: string;
  gpsLat?: number;
  gpsLng?: number;
}

export function checkFloatCeiling(params: {
  dailyFloatLimit: number;
  currentCashInHand: number;
  collectionAmount: number;
}): { allowed: boolean; remainingAfter: number } {
  const remainingAfter = round2(
    params.dailyFloatLimit - (params.currentCashInHand + params.collectionAmount),
  );
  return { allowed: remainingAfter >= 0, remainingAfter };
}

export function computeEodVariance(params: {
  expectedCash: number;
  countedCash: number;
}): { variance: number; status: 'VERIFIED' | 'VARIANCE_FLAGGED' } {
  const variance = round2(params.countedCash - params.expectedCash);
  return {
    variance,
    status: Math.abs(variance) < 0.01 ? 'VERIFIED' : 'VARIANCE_FLAGGED',
  };
}

@Injectable()
export class CollectorsService {
  constructor(private readonly prisma: PrismaService) {}

  async listCollectors(user: AuthUserPayload, branchId?: string) {
    const allowed = resolveAuthorizedBranchIds(user, branchId);
    return this.prisma.collectorProfile.findMany({
      where: allowed ? { branchId: { in: allowed } } : undefined,
      include: {
        user: { select: { id: true, fullName: true, email: true, phone: true } },
        branch: { select: { id: true, code: true, name: true } },
        zone: true,
      },
      orderBy: { collectorCode: 'asc' },
    });
  }

  async syncOfflineBatch(user: AuthUserPayload, items: OfflineCollectionItem[]) {
    const profile = await this.prisma.collectorProfile.findUnique({
      where: { userId: user.sub },
    });
    if (!profile) throw new NotFoundException('Collector profile not found.');
    if (profile.isLocked) {
      throw new BadRequestException(
        'Collector account is locked pending prior-day EOD reconciliation.',
      );
    }

    const results: Array<{ idempotencyKey: string; status: 'posted' | 'duplicate' | 'rejected'; reason?: string }> = [];
    let runningCash = Number(profile.cashInHand);

    for (const item of items) {
      const existing = await this.prisma.collectorTransaction.findUnique({
        where: { idempotencyKey: item.idempotencyKey },
      });
      if (existing) {
        results.push({ idempotencyKey: item.idempotencyKey, status: 'duplicate' });
        continue;
      }

      const cap = checkFloatCeiling({
        dailyFloatLimit: Number(profile.dailyFloatLimit),
        currentCashInHand: runningCash,
        collectionAmount: item.amount,
      });
      if (!cap.allowed) {
        results.push({
          idempotencyKey: item.idempotencyKey,
          status: 'rejected',
          reason: `Exceeds daily float limit (${profile.dailyFloatLimit} XAF). Hand over cash at branch.`,
        });
        continue;
      }

      await this.prisma.$transaction(async (tx) => {
        await tx.collectorTransaction.create({
          data: {
            collectorId: profile.id,
            branchId: profile.branchId,
            clientUserId: item.clientUserId,
            targetType: item.targetType,
            targetId: item.targetId,
            amount: item.amount,
            receiptNumber: item.receiptNumber,
            idempotencyKey: item.idempotencyKey,
            gpsLat: item.gpsLat,
            gpsLng: item.gpsLng,
            capturedAt: new Date(item.capturedAt),
          },
        });

        await tx.collectorProfile.update({
          where: { id: profile.id },
          data: { cashInHand: { increment: item.amount } },
        });

        if (item.targetType === 'GOAL' && item.targetId) {
          await tx.goal.update({
            where: { id: item.targetId },
            data: {
              currentPrincipal: { increment: item.amount },
              totalDeposits: { increment: item.amount },
            },
          });
        } else if (item.targetType === 'WALLET') {
          await tx.wallet.update({
            where: { userId: item.clientUserId },
            data: { availableBalance: { increment: item.amount } },
          });
        }
      });

      runningCash = round2(runningCash + item.amount);
      results.push({ idempotencyKey: item.idempotencyKey, status: 'posted' });
    }

    return {
      syncedCount: results.filter((r) => r.status === 'posted').length,
      duplicateCount: results.filter((r) => r.status === 'duplicate').length,
      rejectedCount: results.filter((r) => r.status === 'rejected').length,
      cashInHand: runningCash,
      results,
    };
  }

  async verifyEod(user: AuthUserPayload, eodId: string, countedCash: number, note?: string) {
    const sheet = await this.prisma.collectorEodReconciliation.findUnique({ where: { id: eodId } });
    if (!sheet) throw new NotFoundException('EOD reconciliation sheet not found.');
    assertCanAccessBranch(user, sheet.branchId);

    const check = computeEodVariance({
      expectedCash: Number(sheet.expectedCash),
      countedCash,
    });

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.collectorEodReconciliation.update({
        where: { id: eodId },
        data: {
          countedCash,
          variance: check.variance,
          status: check.status,
          verifiedBy: user.sub,
          verifiedAt: new Date(),
          note,
        },
      });
      await tx.collectorProfile.update({
        where: { id: sheet.collectorId },
        data: { cashInHand: 0, isLocked: check.status === 'VARIANCE_FLAGGED' },
      });
      return updated;
    });
  }
}
