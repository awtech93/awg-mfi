import { BadRequestException, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Body, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsBoolean, IsEnum, IsNumber, IsOptional, IsString, Min } from 'class-validator';
import { GoalWithdrawalPolicy, RecurringFrequency } from '@prisma/client';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { calculateEarlyWithdrawal, computeSavingsProjection, round2 } from '../../common/math/savings-compounding';
import { v4 as uuid } from 'uuid';

class CreateGoalDto {
  @IsString()
  categoryId!: string;

  @IsString()
  savingsProductId!: string;

  @IsString()
  title!: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsNumber()
  @Min(1)
  targetAmount!: number;

  @IsString()
  targetDate!: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  initialDeposit?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  recurringAmount?: number;

  @IsOptional()
  @IsEnum(RecurringFrequency)
  recurringFrequency?: RecurringFrequency;

  @IsOptional()
  @IsBoolean()
  isGroupGoal?: boolean;

  @IsOptional()
  @IsEnum(GoalWithdrawalPolicy)
  withdrawalPolicy?: GoalWithdrawalPolicy;

  @IsOptional()
  @IsNumber()
  voteApprovalThreshold?: number;
}

class GoalAmountDto {
  @IsNumber()
  @Min(1)
  amount!: number;

  @IsOptional()
  @IsString()
  note?: string;

  @IsOptional()
  @IsString()
  idempotencyKey?: string;
}

@ApiTags('Goals')
@ApiBearerAuth()
@Controller('goals')
export class GoalsController {
  constructor(private readonly prisma: PrismaService) {}

  @Get('categories')
  async categories() {
    return this.prisma.goalCategory.findMany({ orderBy: { name: 'asc' } });
  }

  @Get()
  async listMyGoals(@Req() req: { user: AuthUserPayload }) {
    const goals = await this.prisma.goal.findMany({
      where: {
        OR: [
          { userId: req.user.sub },
          { members: { some: { userId: req.user.sub } } },
        ],
      },
      include: {
        category: true,
        savingsProduct: { include: { type: true } },
        members: { include: { user: { select: { id: true, fullName: true, email: true } } } },
        freezes: { where: { isActive: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
    return goals;
  }

  @Get(':id')
  async getOne(@Param('id') id: string, @Req() req: { user: AuthUserPayload }) {
    const goal = await this.prisma.goal.findUnique({
      where: { id },
      include: {
        category: true,
        savingsProduct: { include: { type: true } },
        members: { include: { user: { select: { id: true, fullName: true, email: true } } } },
        transactions: { orderBy: { createdAt: 'desc' }, take: 50 },
        freezes: { where: { isActive: true } },
        withdrawalRequests: {
          where: { status: 'pending' },
          include: { votes: true },
        },
      },
    });
    if (!goal) throw new NotFoundException('Goal not found.');
    const isMember =
      goal.userId === req.user.sub ||
      goal.members.some((m) => m.userId === req.user.sub);
    if (!isMember && req.user.userType === 'CLIENT') {
      throw new ForbiddenException('Access denied to this goal.');
    }
    return goal;
  }

  /**
   * Corrected goal creation flow:
   * User starts from "Create Goal", enters goal details in Step 1, selects
   * the linked MFI Savings Product in Step 2, and confirms in Step 3.
   */
  @Post()
  async create(@Body() dto: CreateGoalDto, @Req() req: { user: AuthUserPayload }) {
    const product = await this.prisma.savingsProduct.findUnique({
      where: { id: dto.savingsProductId },
    });
    if (!product || !product.isActive) {
      throw new BadRequestException('Selected savings product is unavailable.');
    }

    const user = await this.prisma.user.findUnique({ where: { id: req.user.sub } });
    if (!user || !user.homeBranchId) {
      throw new BadRequestException('Client must belong to a home branch before creating goals.');
    }

    const initialDeposit = round2(dto.initialDeposit ?? 0);
    if (initialDeposit > 0 && initialDeposit < Number(product.minOpeningDeposit)) {
      throw new BadRequestException(
        `Initial deposit must be at least ${product.minOpeningDeposit} ${product.currency} for ${product.name}.`,
      );
    }

    const targetDate = new Date(dto.targetDate);
    if (Number.isNaN(targetDate.getTime())) {
      throw new BadRequestException('Invalid target date.');
    }

    const now = new Date();
    const maturityDate =
      product.lockInMonths > 0
        ? new Date(now.getFullYear(), now.getMonth() + product.lockInMonths, now.getDate())
        : null;

    const termMonths = Math.max(
      1,
      Math.round((targetDate.getTime() - now.getTime()) / (1000 * 60 * 60 * 24 * 30.4375)),
    );

    const projection = computeSavingsProjection({
      initialDeposit,
      recurringAmount: dto.recurringAmount ?? 0,
      recurringFrequency: dto.recurringFrequency ?? 'MONTHLY',
      annualInterestRatePct: Number(product.annualInterestRate),
      compoundingFrequency: product.compoundingFrequency,
      termMonths,
    });

    const goal = await this.prisma.$transaction(async (tx) => {
      if (initialDeposit > 0) {
        const wallet = await tx.wallet.findUnique({ where: { userId: user.id } });
        if (!wallet || Number(wallet.availableBalance) < initialDeposit) {
          throw new BadRequestException('Insufficient wallet balance for initial deposit.');
        }
        await tx.wallet.update({
          where: { id: wallet.id },
          data: { availableBalance: { decrement: initialDeposit } },
        });
        await tx.walletTransaction.create({
          data: {
            walletId: wallet.id,
            homeBranchId: user.homeBranchId!,
            originatingBranchId: user.homeBranchId!,
            type: 'goal_deposit',
            channel: 'wallet',
            amount: initialDeposit,
            reference: `WGD-${Date.now()}-${uuid().slice(0, 6).toUpperCase()}`,
            description: `Initial deposit to goal: ${dto.title}`,
          },
        });
      }

      const created = await tx.goal.create({
        data: {
          userId: user.id,
          branchId: user.homeBranchId!,
          categoryId: dto.categoryId,
          savingsProductId: product.id,
          title: dto.title.trim(),
          description: dto.description?.trim() ?? '',
          currency: 'XAF',
          targetAmount: dto.targetAmount,
          currentPrincipal: initialDeposit,
          totalDeposits: initialDeposit,
          recurringAmount: dto.recurringAmount ?? 0,
          recurringFrequency: dto.recurringFrequency ?? 'MONTHLY',
          targetDate,
          maturityDate,
          isGroupGoal: dto.isGroupGoal ?? false,
          withdrawalPolicy: dto.withdrawalPolicy ?? 'CREATOR_ONLY',
          voteApprovalThreshold: dto.voteApprovalThreshold ?? 50,
        },
        include: { category: true, savingsProduct: { include: { type: true } } },
      });

      await tx.goalMember.create({
        data: {
          goalId: created.id,
          userId: user.id,
          role: 'owner',
          contributedAmount: initialDeposit,
          ownershipPct: 100,
        },
      });

      if (initialDeposit > 0) {
        await tx.goalTransaction.create({
          data: {
            goalId: created.id,
            userId: user.id,
            type: 'deposit',
            amount: initialDeposit,
            channel: 'wallet',
            note: 'Initial goal deposit',
          },
        });
      }

      return created;
    });

    return { goal, projection };
  }

  @Post(':id/deposit')
  async deposit(
    @Param('id') id: string,
    @Body() dto: GoalAmountDto,
    @Req() req: { user: AuthUserPayload },
  ) {
    const amount = round2(dto.amount);
    return this.prisma.$transaction(async (tx) => {
      const goal = await tx.goal.findUnique({ where: { id } });
      if (!goal) throw new NotFoundException('Goal not found.');

      const wallet = await tx.wallet.findUnique({ where: { userId: req.user.sub } });
      if (!wallet || Number(wallet.availableBalance) < amount) {
        throw new BadRequestException('Insufficient wallet balance.');
      }

      await tx.wallet.update({
        where: { id: wallet.id },
        data: { availableBalance: { decrement: amount } },
      });
      await tx.walletTransaction.create({
        data: {
          walletId: wallet.id,
          homeBranchId: goal.branchId,
          originatingBranchId: req.user.homeBranchId ?? goal.branchId,
          type: 'goal_deposit',
          channel: 'wallet',
          amount,
          reference: `GDP-${Date.now()}-${uuid().slice(0, 6).toUpperCase()}`,
          idempotencyKey: dto.idempotencyKey,
          description: `Deposit to ${goal.title}`,
        },
      });

      const updated = await tx.goal.update({
        where: { id: goal.id },
        data: {
          currentPrincipal: { increment: amount },
          totalDeposits: { increment: amount },
        },
      });

      await tx.goalTransaction.create({
        data: {
          goalId: goal.id,
          userId: req.user.sub,
          type: 'deposit',
          amount,
          channel: 'wallet',
          idempotencyKey: dto.idempotencyKey,
          note: dto.note ?? 'Savings deposit from wallet',
        },
      });

      return updated;
    });
  }

  @Post(':id/withdraw')
  async withdraw(
    @Param('id') id: string,
    @Body() dto: GoalAmountDto,
    @Req() req: { user: AuthUserPayload },
  ) {
    const amount = round2(dto.amount);
    return this.prisma.$transaction(async (tx) => {
      const goal = await tx.goal.findUnique({
        where: { id },
        include: { savingsProduct: true, freezes: { where: { isActive: true } } },
      });
      if (!goal) throw new NotFoundException('Goal not found.');
      if (goal.userId !== req.user.sub && req.user.userType === 'CLIENT') {
        throw new ForbiddenException('Only the goal owner can withdraw.');
      }

      const frozenAmount = goal.freezes.reduce((s, f) => s + Number(f.amount), 0);
      const totalBalance = Number(goal.currentPrincipal) + Number(goal.accruedInterest);
      const availableBalance = Math.max(0, totalBalance - frozenAmount);
      if (amount > availableBalance) {
        throw new BadRequestException(
          `Insufficient unlocked balance. Available: ${availableBalance} XAF (Frozen as loan collateral: ${frozenAmount} XAF).`,
        );
      }

      const penalty = calculateEarlyWithdrawal({
        requestedAmount: amount,
        lockInMonths: goal.savingsProduct.lockInMonths,
        maturityDate: goal.maturityDate,
        earlyWithdrawalAllowed: goal.savingsProduct.earlyWithdrawalAllowed,
        earlyWithdrawalPenaltyPct: Number(goal.savingsProduct.earlyWithdrawalPenaltyPct),
      });

      const wallet = await tx.wallet.findUnique({ where: { userId: req.user.sub } });
      if (!wallet) throw new NotFoundException('Wallet not found.');

      await tx.goal.update({
        where: { id: goal.id },
        data: {
          currentPrincipal: { decrement: Math.min(amount, Number(goal.currentPrincipal)) },
          totalWithdrawals: { increment: amount },
        },
      });

      await tx.wallet.update({
        where: { id: wallet.id },
        data: { availableBalance: { increment: penalty.netPayout } },
      });

      await tx.walletTransaction.create({
        data: {
          walletId: wallet.id,
          homeBranchId: goal.branchId,
          originatingBranchId: req.user.homeBranchId ?? goal.branchId,
          type: 'goal_withdrawal',
          channel: 'wallet',
          amount: penalty.netPayout,
          feeAmount: penalty.penaltyAmount,
          reference: `GWD-${Date.now()}-${uuid().slice(0, 6).toUpperCase()}`,
          description: `Withdrawal from ${goal.title}`,
        },
      });

      await tx.goalTransaction.create({
        data: {
          goalId: goal.id,
          userId: req.user.sub,
          type: 'withdrawal',
          amount,
          penaltyAmount: penalty.penaltyAmount,
          channel: 'wallet',
          note: penalty.isWithinLockIn
            ? `Early withdrawal penalty applied (${penalty.penaltyPct}%)`
            : 'Savings withdrawal to wallet',
        },
      });

      return { ...penalty, goalId: goal.id };
    });
  }
}
