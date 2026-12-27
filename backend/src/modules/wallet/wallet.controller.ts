import { BadRequestException, Controller, Get, Post, Body, Req, NotFoundException } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsNumber, IsOptional, IsString, Min } from 'class-validator';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { round2 } from '../../common/math/savings-compounding';
import { v4 as uuid } from 'uuid';

class WalletMoveDto {
  @IsNumber()
  @Min(100)
  amount!: number;

  @IsOptional()
  @IsString()
  channel?: string;

  @IsOptional()
  @IsString()
  description?: string;
}

@ApiTags('Wallet (Single Currency)')
@ApiBearerAuth()
@Controller('wallet')
export class WalletController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  async getWallet(@Req() req: { user: AuthUserPayload }) {
    const user = await this.prisma.user.findUnique({
      where: { id: req.user.sub },
      select: { id: true, clientCode: true, fullName: true, homeBranch: true },
    });
    const wallet = await this.prisma.wallet.findUnique({
      where: { userId: req.user.sub },
      include: {
        transactions: { orderBy: { createdAt: 'desc' }, take: 50 },
      },
    });
    if (!wallet || !user) throw new NotFoundException('Wallet not found.');

    return {
      ...wallet,
      qrPayload: JSON.stringify({
        type: 'awg_mfi_client',
        clientId: user.id,
        clientCode: user.clientCode,
        branchCode: user.homeBranch?.code ?? 'DLA-01',
      }),
    };
  }

  @Post('deposit')
  async deposit(@Body() dto: WalletMoveDto, @Req() req: { user: AuthUserPayload }) {
    const amount = round2(dto.amount);
    const wallet = await this.prisma.wallet.findUnique({ where: { userId: req.user.sub } });
    if (!wallet) throw new NotFoundException('Wallet not found.');

    const user = await this.prisma.user.findUnique({ where: { id: req.user.sub } });
    const branchId = user?.homeBranchId;
    if (!branchId) throw new BadRequestException('No home branch configured.');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.wallet.update({
        where: { id: wallet.id },
        data: { availableBalance: { increment: amount } },
      });
      const txn = await tx.walletTransaction.create({
        data: {
          walletId: wallet.id,
          homeBranchId: branchId,
          originatingBranchId: branchId,
          type: 'deposit',
          channel: dto.channel ?? 'mobile_money',
          amount,
          reference: `DEP-${Date.now()}-${uuid().slice(0, 6).toUpperCase()}`,
          description: dto.description ?? 'Wallet cash-in',
        },
      });
      return { wallet: updated, transaction: txn };
    });
  }

  @Post('withdraw')
  async withdraw(@Body() dto: WalletMoveDto, @Req() req: { user: AuthUserPayload }) {
    const amount = round2(dto.amount);
    const wallet = await this.prisma.wallet.findUnique({ where: { userId: req.user.sub } });
    if (!wallet || Number(wallet.availableBalance) < amount) {
      throw new BadRequestException('Insufficient wallet balance.');
    }

    const user = await this.prisma.user.findUnique({ where: { id: req.user.sub } });
    const branchId = user?.homeBranchId;
    if (!branchId) throw new BadRequestException('No home branch configured.');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.wallet.update({
        where: { id: wallet.id },
        data: { availableBalance: { decrement: amount } },
      });
      const txn = await tx.walletTransaction.create({
        data: {
          walletId: wallet.id,
          homeBranchId: branchId,
          originatingBranchId: branchId,
          type: 'withdrawal',
          channel: dto.channel ?? 'mobile_money',
          amount,
          reference: `WDR-${Date.now()}-${uuid().slice(0, 6).toUpperCase()}`,
          description: dto.description ?? 'Wallet withdrawal',
        },
      });
      return { wallet: updated, transaction: txn };
    });
  }
}
