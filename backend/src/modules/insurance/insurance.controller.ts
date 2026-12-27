import { Body, Controller, Get, NotFoundException, Param, Post, Query, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsNumber, IsOptional, IsString, Min } from 'class-validator';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { resolveAuthorizedBranchIds } from '../../common/guards/branch-scope.guard';

class SubscribeInsuranceDto {
  @IsString()
  productId!: string;

  @IsOptional()
  @IsString()
  beneficiaryName?: string;

  @IsOptional()
  @IsString()
  beneficiaryRel?: string;

  @IsOptional()
  @IsString()
  occupation?: string;
}

class SubmitClaimDto {
  @IsString()
  subscriptionId!: string;

  @IsString()
  careType!: string;

  @IsNumber()
  @Min(1)
  claimAmount!: number;

  @IsString()
  description!: string;
}

@ApiTags('Insurance')
@ApiBearerAuth()
@Controller('insurance')
export class InsuranceController {
  constructor(private readonly prisma: PrismaService) {}

  @Get('products')
  listProducts() {
    return this.prisma.insuranceProduct.findMany({ where: { isActive: true } });
  }

  @Get('policies')
  listPolicies(@Req() req: { user: AuthUserPayload }, @Query('branchId') branchId?: string) {
    if (req.user.userType === 'CLIENT') {
      return this.prisma.insuranceSubscription.findMany({
        where: { userId: req.user.sub },
        include: { product: true, claims: true },
        orderBy: { createdAt: 'desc' },
      });
    }
    const allowed = resolveAuthorizedBranchIds(req.user, branchId);
    return this.prisma.insuranceSubscription.findMany({
      where: allowed ? { branchId: { in: allowed } } : undefined,
      include: {
        product: true,
        user: { select: { fullName: true, clientCode: true } },
        branch: { select: { code: true, name: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  @Post('subscribe')
  async subscribe(@Body() dto: SubscribeInsuranceDto, @Req() req: { user: AuthUserPayload }) {
    const product = await this.prisma.insuranceProduct.findUnique({ where: { id: dto.productId } });
    if (!product) throw new NotFoundException('Insurance product not found.');
    const user = await this.prisma.user.findUnique({ where: { id: req.user.sub } });
    const policyNumber = `POL-${Date.now().toString().slice(-7)}`;
    const now = new Date();
    return this.prisma.insuranceSubscription.create({
      data: {
        userId: req.user.sub,
        branchId: user?.homeBranchId ?? '',
        productId: product.id,
        policyNumber,
        status: 'ACTIVE',
        annualPremium: product.annualPremium,
        beneficiaryName: dto.beneficiaryName ?? '',
        beneficiaryRel: dto.beneficiaryRel ?? '',
        occupation: dto.occupation ?? '',
        endDate: new Date(now.getFullYear() + 1, now.getMonth(), now.getDate()),
      },
      include: { product: true },
    });
  }

  @Post('claims')
  async submitClaim(@Body() dto: SubmitClaimDto, @Req() req: { user: AuthUserPayload }) {
    return this.prisma.insuranceClaim.create({
      data: {
        subscriptionId: dto.subscriptionId,
        userId: req.user.sub,
        careType: dto.careType,
        claimAmount: dto.claimAmount,
        description: dto.description,
      },
    });
  }

  @Get('claims/:claimId')
  async getClaim(@Param('claimId') claimId: string) {
    const claim = await this.prisma.insuranceClaim.findUnique({
      where: { id: claimId },
      include: { subscription: { include: { product: true } } },
    });
    if (!claim) throw new NotFoundException('Claim not found.');
    return claim;
  }
}
