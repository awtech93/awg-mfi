import { Body, Controller, Get, Param, Patch, Post, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsBoolean, IsNumber, IsOptional, IsString, Min } from 'class-validator';
import { PrismaService } from '../../common/prisma.service';
import { HqOnly, resolveAuthorizedBranchIds } from '../../common/guards/branch-scope.guard';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { Public } from '../../common/public.decorator';
import { LedgerService } from '../ledger/ledger.service';

class CreateBranchDto {
  @IsString()
  code!: string;

  @IsString()
  name!: string;

  @IsString()
  region!: string;

  @IsString()
  city!: string;

  @IsOptional()
  @IsString()
  address?: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  vaultCashLimit?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  loanApprovalLimit?: number;

  @IsOptional()
  @IsBoolean()
  isHeadquarters?: boolean;
}

class VaultTransferDto {
  @IsString()
  fromBranchCode!: string;

  @IsString()
  toBranchCode!: string;

  @IsNumber()
  @Min(1)
  amount!: number;

  @IsString()
  description!: string;
}

@ApiTags('Branches')
@Controller('branches')
export class BranchesController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
  ) {}

  @Public()
  @Get('public')
  async listPublicBranches() {
    return this.prisma.branch.findMany({
      where: { status: 'ACTIVE', isHeadquarters: false },
      select: { id: true, code: true, name: true, city: true, region: true, address: true, phone: true },
      orderBy: { name: 'asc' },
    });
  }

  @ApiBearerAuth()
  @Get()
  async listAuthorizedBranches(@Req() req: { user: AuthUserPayload }) {
    const allowed = resolveAuthorizedBranchIds(req.user);
    return this.prisma.branch.findMany({
      where: allowed ? { id: { in: allowed } } : undefined,
      include: {
        _count: {
          select: { clients: true, goals: true, loans: true, collectors: true },
        },
        ledgerAccounts: { where: { accountType: 'BRANCH_VAULT' } },
      },
      orderBy: [{ isHeadquarters: 'desc' }, { code: 'asc' }],
    });
  }

  @ApiBearerAuth()
  @HqOnly()
  @Post()
  async createBranch(@Body() dto: CreateBranchDto) {
    const branch = await this.prisma.$transaction(async (tx) => {
      const created = await tx.branch.create({
        data: {
          code: dto.code.trim().toUpperCase(),
          name: dto.name.trim(),
          region: dto.region.trim(),
          city: dto.city.trim(),
          address: dto.address?.trim() ?? '',
          vaultCashLimit: dto.vaultCashLimit ?? 50000000,
          loanApprovalLimit: dto.loanApprovalLimit ?? 2000000,
          isHeadquarters: dto.isHeadquarters ?? false,
        },
      });
      await tx.ledgerAccount.create({
        data: {
          code: `1000-${created.code}-VAULT`,
          name: `${created.name} Vault`,
          accountType: 'BRANCH_VAULT',
          branchId: created.id,
          currency: 'XAF',
          balance: 0,
        },
      });
      return created;
    });
    return branch;
  }

  @ApiBearerAuth()
  @HqOnly()
  @Patch(':branchId')
  async updateBranch(@Param('branchId') branchId: string, @Body() dto: Partial<CreateBranchDto>) {
    return this.prisma.branch.update({
      where: { id: branchId },
      data: {
        ...(dto.name ? { name: dto.name } : {}),
        ...(dto.vaultCashLimit !== undefined ? { vaultCashLimit: dto.vaultCashLimit } : {}),
        ...(dto.loanApprovalLimit !== undefined ? { loanApprovalLimit: dto.loanApprovalLimit } : {}),
      },
    });
  }

  @ApiBearerAuth()
  @HqOnly()
  @Post('vault-transfer')
  async transferBetweenVaults(
    @Body() dto: VaultTransferDto,
    @Req() req: { user: AuthUserPayload },
  ) {
    return this.ledger.postBalancedEntry({
      description: `HQ Vault Transfer: ${dto.description}`,
      createdBy: req.user.sub,
      legs: [
        { accountCode: dto.toBranchCode, direction: 'DEBIT', amount: dto.amount },
        { accountCode: dto.fromBranchCode, direction: 'CREDIT', amount: dto.amount },
      ],
    });
  }
}
