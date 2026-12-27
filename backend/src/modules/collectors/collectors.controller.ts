import { Body, Controller, Get, Param, Post, Query, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsArray, IsNumber, IsOptional, IsString } from 'class-validator';
import { CollectorsService, OfflineCollectionItem } from './collectors.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { PrismaService } from '../../common/prisma.service';
import { resolveAuthorizedBranchIds } from '../../common/guards/branch-scope.guard';

class SyncBatchDto {
  @IsArray()
  items!: OfflineCollectionItem[];
}

class VerifyEodDto {
  @IsNumber()
  countedCash!: number;

  @IsOptional()
  @IsString()
  note?: string;
}

@ApiTags('Daily Collectors & EOD')
@ApiBearerAuth()
@Controller('collector')
export class CollectorsController {
  constructor(
    private readonly collectors: CollectorsService,
    private readonly prisma: PrismaService,
  ) {}

  @Get()
  list(@Req() req: { user: AuthUserPayload }, @Query('branchId') branchId?: string) {
    return this.collectors.listCollectors(req.user, branchId);
  }

  @Get('route-clients')
  async routeClients(@Req() req: { user: AuthUserPayload }) {
    const profile = await this.prisma.collectorProfile.findUnique({
      where: { userId: req.user.sub },
    });
    const branchId = profile?.branchId ?? req.user.homeBranchId;
    if (!branchId) return [];
    return this.prisma.user.findMany({
      where: { userType: 'CLIENT', homeBranchId: branchId, isActive: true },
      select: {
        id: true,
        fullName: true,
        phone: true,
        clientCode: true,
        goals: {
          select: { id: true, title: true, currentPrincipal: true, targetAmount: true },
        },
      },
      orderBy: { fullName: 'asc' },
    });
  }

  @Post('sync')
  sync(@Req() req: { user: AuthUserPayload }, @Body() dto: SyncBatchDto) {
    return this.collectors.syncOfflineBatch(req.user, dto.items);
  }

  @Get('eod')
  async listEod(@Req() req: { user: AuthUserPayload }, @Query('branchId') branchId?: string) {
    const allowed = resolveAuthorizedBranchIds(req.user, branchId);
    return this.prisma.collectorEodReconciliation.findMany({
      where: allowed ? { branchId: { in: allowed } } : undefined,
      include: {
        collector: { include: { user: { select: { fullName: true } } } },
        branch: { select: { code: true, name: true } },
      },
      orderBy: { submittedAt: 'desc' },
    });
  }

  @Post('eod/:eodId/verify')
  verifyEod(
    @Param('eodId') eodId: string,
    @Body() dto: VerifyEodDto,
    @Req() req: { user: AuthUserPayload },
  ) {
    return this.collectors.verifyEod(req.user, eodId, dto.countedCash, dto.note);
  }
}
