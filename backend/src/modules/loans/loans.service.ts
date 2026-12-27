import { Injectable, BadRequestException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { assertCanAccessBranch, resolveAuthorizedBranchIds } from '../../common/guards/branch-scope.guard';
import { round2 } from '../../common/math/savings-compounding';

/**
 * Pure domain helper deciding whether a loan stays within Branch Manager
 * approval authority or escalates automatically to the HQ Credit Committee.
 */
export function resolveInitialLoanStatus(params: {
  loanAmount: number;
  branchLoanApprovalLimit: number;
}): 'PENDING_BRANCH' | 'PENDING_HQ_COMMITTEE' {
  return params.loanAmount <= params.branchLoanApprovalLimit
    ? 'PENDING_BRANCH'
    : 'PENDING_HQ_COMMITTEE';
}

export function validateSavingsCollateralLtv(params: {
  requestedAmount: number;
  collateralBalance: number;
  existingOutstanding: number;
  maxLtvPct: number;
}): { maxBorrowable: number; allowed: boolean } {
  const capacity = params.collateralBalance * (params.maxLtvPct / 100);
  const maxBorrowable = round2(Math.max(0, capacity - params.existingOutstanding));
  return {
    maxBorrowable,
    allowed: params.requestedAmount <= maxBorrowable + 0.01,
  };
}

@Injectable()
export class LoansService {
  constructor(private readonly prisma: PrismaService) {}

  async listProducts() {
    return this.prisma.loanProduct.findMany({
      where: { isActive: true },
      orderBy: { name: 'asc' },
    });
  }

  async listLoans(user: AuthUserPayload, branchId?: string) {
    if (user.userType === 'CLIENT') {
      return this.prisma.loan.findMany({
        where: { userId: user.sub },
        include: { product: true, repayments: { orderBy: { createdAt: 'desc' } } },
        orderBy: { createdAt: 'desc' },
      });
    }

    const allowed = resolveAuthorizedBranchIds(user, branchId);
    return this.prisma.loan.findMany({
      where: allowed ? { branchId: { in: allowed } } : undefined,
      include: {
        product: true,
        branch: { select: { id: true, code: true, name: true } },
        user: { select: { id: true, fullName: true, email: true, clientCode: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async apply(
    user: AuthUserPayload,
    dto: {
      productId: string;
      name: string;
      amount: number;
      termMonths: number;
      collateralGoalIds?: string[];
    },
  ) {
    const product = await this.prisma.loanProduct.findUnique({ where: { id: dto.productId } });
    if (!product || !product.isActive) throw new NotFoundException('Loan product not found.');

    const client = await this.prisma.user.findUnique({
      where: { id: user.sub },
      include: { homeBranch: true },
    });
    if (!client?.homeBranch) throw new BadRequestException('Client home branch is required.');

    if (dto.amount < Number(product.minLoanAmount) || dto.amount > Number(product.maxLoanAmount)) {
      throw new BadRequestException(
        `Loan amount must be between ${product.minLoanAmount} and ${product.maxLoanAmount} XAF.`,
      );
    }

    const goalIds = dto.collateralGoalIds ?? [];
    if (product.collateralMode === 'PORTFOLIO_BACKED') {
      if (goalIds.length === 0) {
        throw new BadRequestException('Select at least one funded savings goal as collateral.');
      }
      const goals = await this.prisma.goal.findMany({
        where: { id: { in: goalIds }, userId: user.sub },
      });
      const collateralBalance = goals.reduce(
        (sum, g) => sum + Number(g.currentPrincipal) + Number(g.accruedInterest),
        0,
      );
      const activeLoans = await this.prisma.loan.findMany({
        where: { userId: user.sub, status: { in: ['ACTIVE', 'APPROVED'] } },
      });
      const existing = activeLoans.reduce((s, l) => s + Number(l.outstandingBalance), 0);
      const ltv = validateSavingsCollateralLtv({
        requestedAmount: dto.amount,
        collateralBalance,
        existingOutstanding: existing,
        maxLtvPct: Number(product.maxLtvPercentage),
      });
      if (!ltv.allowed) {
        throw new BadRequestException(
          `Requested amount exceeds savings-backed LTV limit. Max borrowable: ${ltv.maxBorrowable} XAF.`,
        );
      }
    }

    const annualRate = Number(product.annualInterestRate);
    const totalRepayable = round2(dto.amount * (1 + (annualRate / 100) * (dto.termMonths / 12)));
    const underwritingFee = round2(
      dto.amount * (annualRate / 100) * (Number(product.underwritingFeePct) / 100) * (dto.termMonths / 12),
    );
    const installmentAmount = round2(totalRepayable / Math.max(1, dto.termMonths));

    const initialStatus = resolveInitialLoanStatus({
      loanAmount: dto.amount,
      branchLoanApprovalLimit: Number(client.homeBranch.loanApprovalLimit),
    });

    return this.prisma.loan.create({
      data: {
        userId: user.sub,
        branchId: client.homeBranch.id,
        productId: product.id,
        name: dto.name.trim(),
        currency: 'XAF',
        loanAmount: dto.amount,
        totalRepayable,
        outstandingBalance: totalRepayable,
        annualInterestRate: annualRate,
        underwritingFee,
        termMonths: dto.termMonths,
        installmentAmount,
        collateralGoalIds: goalIds,
        status: initialStatus,
        dueDate: new Date(Date.now() + dto.termMonths * 30 * 86400000),
      },
      include: { product: true },
    });
  }

  async approve(user: AuthUserPayload, loanId: string) {
    const loan = await this.prisma.loan.findUnique({ where: { id: loanId } });
    if (!loan) throw new NotFoundException('Loan not found.');
    assertCanAccessBranch(user, loan.branchId);

    if (loan.status === 'PENDING_HQ_COMMITTEE' && user.scope !== 'HQ') {
      throw new ForbiddenException(
        'This loan exceeds the branch approval ceiling and requires HQ Credit Committee approval.',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.loan.update({
        where: { id: loanId },
        data: {
          status: 'ACTIVE',
          approvedBy: user.sub,
          disbursedAt: new Date(),
          nextCollectionAt: new Date(Date.now() + 30 * 86400000),
        },
      });

      const wallet = await tx.wallet.findUnique({ where: { userId: loan.userId } });
      if (wallet) {
        await tx.wallet.update({
          where: { id: wallet.id },
          data: { availableBalance: { increment: loan.loanAmount } },
        });
      }

      if (loan.collateralGoalIds.length > 0) {
        const freezePerGoal = round2(Number(loan.loanAmount) / loan.collateralGoalIds.length);
        for (const gid of loan.collateralGoalIds) {
          await tx.goalFreeze.create({
            data: { goalId: gid, loanId: loan.id, amount: freezePerGoal, isActive: true },
          });
        }
      }

      return updated;
    });
  }
}
