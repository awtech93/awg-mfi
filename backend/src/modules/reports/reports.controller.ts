import { Controller, Get, Query, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { resolveAuthorizedBranchIds } from '../../common/guards/branch-scope.guard';
import { LedgerService } from '../ledger/ledger.service';

@ApiTags('Reports & Executive Dashboards')
@ApiBearerAuth()
@Controller('reports')
export class ReportsController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
  ) {}

  @Get('client-savings')
  async clientSavings(@Req() req: { user: AuthUserPayload }) {
    const goals = await this.prisma.goal.findMany({
      where: { userId: req.user.sub },
      include: { savingsProduct: { include: { type: true } } },
    });

    const totalPrincipal = goals.reduce((s, g) => s + Number(g.currentPrincipal), 0);
    const totalInterest = goals.reduce((s, g) => s + Number(g.accruedInterest), 0);
    const byType = new Map<string, number>();
    const byProduct = new Map<string, { name: string; rate: number; balance: number }>();

    for (const g of goals) {
      const bal = Number(g.currentPrincipal) + Number(g.accruedInterest);
      const tName = g.savingsProduct.type.name;
      byType.set(tName, (byType.get(tName) ?? 0) + bal);
      const prev = byProduct.get(g.savingsProductId) ?? {
        name: g.savingsProduct.name,
        rate: Number(g.savingsProduct.annualInterestRate),
        balance: 0,
      };
      byProduct.set(g.savingsProductId, { ...prev, balance: prev.balance + bal });
    }

    return {
      totalSavingsBalance: totalPrincipal + totalInterest,
      totalPrincipal,
      totalInterest,
      activeGoals: goals.length,
      byGoal: goals.map((g) => ({
        id: g.id,
        title: g.title,
        balance: Number(g.currentPrincipal) + Number(g.accruedInterest),
      })),
      bySavingsType: Array.from(byType.entries()).map(([label, value]) => ({ label, value })),
      byProduct: Array.from(byProduct.values()),
    };
  }

  @Get('dashboard')
  async executiveDashboard(@Req() req: { user: AuthUserPayload }, @Query('branchId') branchId?: string) {
    const allowed = resolveAuthorizedBranchIds(req.user, branchId);
    const branchWhere = allowed ? { branchId: { in: allowed } } : undefined;
    const clientWhere = allowed
      ? { userType: 'CLIENT' as const, homeBranchId: { in: allowed } }
      : { userType: 'CLIENT' as const };

    const [goals, loans, clientsCount, collectors, policiesCount] = await Promise.all([
      this.prisma.goal.findMany({ where: branchWhere }),
      this.prisma.loan.findMany({ where: branchWhere }),
      this.prisma.user.count({ where: clientWhere }),
      this.prisma.collectorProfile.findMany({ where: branchWhere }),
      this.prisma.insuranceSubscription.count({ where: { ...branchWhere, status: 'ACTIVE' } }),
    ]);

    const savingsMobilized = goals.reduce(
      (s, g) => s + Number(g.currentPrincipal) + Number(g.accruedInterest),
      0,
    );
    const activeLoans = loans.filter((l) => l.status === 'ACTIVE');
    const loanPortfolio = activeLoans.reduce((s, l) => s + Number(l.outstandingBalance), 0);
    const par30 = activeLoans
      .filter((l) => l.daysPastDue >= 30)
      .reduce((s, l) => s + Number(l.outstandingBalance), 0);
    const collectorCashInHand = collectors.reduce((s, c) => s + Number(c.cashInHand), 0);

    return {
      scope: req.user.scope,
      branchFilter: allowed,
      savingsMobilized,
      activeSavers: clientsCount,
      loanPortfolio,
      par30Pct: loanPortfolio > 0 ? Math.round((par30 / loanPortfolio) * 10000) / 100 : 0,
      activePolicies: policiesCount,
      collectorCashInHand,
      pendingHqLoans: loans.filter((l) => l.status === 'PENDING_HQ_COMMITTEE').length,
      pendingBranchLoans: loans.filter((l) => l.status === 'PENDING_BRANCH').length,
    };
  }

  @Get('trial-balance')
  async trialBalance(@Req() req: { user: AuthUserPayload }, @Query('branchId') branchId?: string) {
    const allowed = resolveAuthorizedBranchIds(req.user, branchId);
    return this.ledger.getTrialBalance(allowed);
  }
}
