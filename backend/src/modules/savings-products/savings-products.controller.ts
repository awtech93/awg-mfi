import { Body, Controller, Get, NotFoundException, Param, Patch, Post, Query, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsBoolean, IsEnum, IsNumber, IsOptional, IsString, Min } from 'class-validator';
import { CompoundingFrequency, InterestPayoutMode } from '@prisma/client';
import { PrismaService } from '../../common/prisma.service';
import { HqOnly } from '../../common/guards/branch-scope.guard';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { computeSavingsProjection } from '../../common/math/savings-compounding';

class CreateSavingsProductDto {
  @IsString()
  code!: string;

  @IsString()
  name!: string;

  @IsString()
  typeId!: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsNumber()
  @Min(0)
  annualInterestRate!: number;

  @IsEnum(CompoundingFrequency)
  compoundingFrequency!: CompoundingFrequency;

  @IsOptional()
  @IsEnum(InterestPayoutMode)
  interestPayoutMode?: InterestPayoutMode;

  @IsOptional()
  @IsNumber()
  @Min(0)
  minOpeningDeposit?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  minRecurringDeposit?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  lockInMonths?: number;

  @IsOptional()
  @IsBoolean()
  earlyWithdrawalAllowed?: boolean;

  @IsOptional()
  @IsNumber()
  @Min(0)
  earlyWithdrawalPenaltyPct?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  noticePeriodDays?: number;

  @IsOptional()
  @IsString()
  liquidityLabel?: string;
}

@ApiTags('Savings Products')
@ApiBearerAuth()
@Controller('savings-products')
export class SavingsProductsController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async list(@Query('type') typeSlug?: string, @Req() req?: { user: AuthUserPayload }) {
    const branchId = req?.user?.homeBranchId ?? null;
    const products = await this.prisma.savingsProduct.findMany({
      where: {
        isActive: true,
        ...(typeSlug && typeSlug !== 'all' ? { type: { slug: typeSlug } } : {}),
      },
      include: { type: true },
      orderBy: { annualInterestRate: 'desc' },
    });

    if (req?.user?.scope === 'HQ' || !branchId) return products;
    return products.filter(
      (p) => p.enabledBranchIds.length === 0 || p.enabledBranchIds.includes(branchId),
    );
  }

  @Get(':id')
  async getOne(@Param('id') id: string) {
    const product = await this.prisma.savingsProduct.findUnique({
      where: { id },
      include: { type: true },
    });
    if (!product) throw new NotFoundException('Savings product not found.');
    return product;
  }

  @Get(':id/simulate')
  async simulate(
    @Param('id') id: string,
    @Query('initial') initial = '0',
    @Query('monthly') monthly = '25000',
    @Query('months') months = '12',
    @Query('frequency') frequency: 'DAILY' | 'WEEKLY' | 'BIWEEKLY' | 'MONTHLY' = 'MONTHLY',
  ) {
    const product = await this.getOne(id);
    return computeSavingsProjection({
      initialDeposit: Number(initial) || 0,
      recurringAmount: Number(monthly) || 0,
      recurringFrequency: frequency,
      annualInterestRatePct: Number(product.annualInterestRate),
      compoundingFrequency: product.compoundingFrequency,
      termMonths: Number(months) || 12,
    });
  }

  @HqOnly()
  @Post()
  async create(@Body() dto: CreateSavingsProductDto) {
    return this.prisma.savingsProduct.create({
      data: {
        code: dto.code.trim().toUpperCase(),
        name: dto.name.trim(),
        typeId: dto.typeId,
        description: dto.description ?? '',
        currency: 'XAF',
        annualInterestRate: dto.annualInterestRate,
        compoundingFrequency: dto.compoundingFrequency,
        interestPayoutMode: dto.interestPayoutMode ?? 'CAPITALIZED',
        minOpeningDeposit: dto.minOpeningDeposit ?? 0,
        minRecurringDeposit: dto.minRecurringDeposit ?? 0,
        lockInMonths: dto.lockInMonths ?? 0,
        earlyWithdrawalAllowed: dto.earlyWithdrawalAllowed ?? true,
        earlyWithdrawalPenaltyPct: dto.earlyWithdrawalPenaltyPct ?? 0,
        noticePeriodDays: dto.noticePeriodDays ?? 0,
        liquidityLabel: dto.liquidityLabel ?? ((dto.lockInMonths ?? 0) > 0 ? `Locked (${dto.lockInMonths}M+)` : 'Instant'),
      },
      include: { type: true },
    });
  }

  @HqOnly()
  @Patch(':id')
  async update(@Param('id') id: string, @Body() dto: Partial<CreateSavingsProductDto> & { isActive?: boolean }) {
    return this.prisma.savingsProduct.update({
      where: { id },
      data: {
        ...(dto.name ? { name: dto.name } : {}),
        ...(dto.description !== undefined ? { description: dto.description } : {}),
        ...(dto.annualInterestRate !== undefined ? { annualInterestRate: dto.annualInterestRate } : {}),
        ...(dto.earlyWithdrawalPenaltyPct !== undefined ? { earlyWithdrawalPenaltyPct: dto.earlyWithdrawalPenaltyPct } : {}),
        ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
      },
      include: { type: true },
    });
  }
}
