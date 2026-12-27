import { Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { ConfigModule } from '@nestjs/config';
import { JwtModule } from '@nestjs/jwt';
import { ScheduleModule } from '@nestjs/schedule';
import { PrismaService } from './common/prisma.service';
import { JwtAuthGuard } from './common/guards/jwt-auth.guard';
import { BranchScopeGuard } from './common/guards/branch-scope.guard';
import { PermissionsGuard } from './common/guards/permissions.guard';
import { LedgerService } from './modules/ledger/ledger.service';
import { AuthController } from './modules/auth/auth.controller';
import { BranchesController } from './modules/branches/branches.controller';
import { SavingsProductsController } from './modules/savings-products/savings-products.controller';
import { GoalsController } from './modules/goals/goals.controller';
import { WalletController } from './modules/wallet/wallet.controller';
import { LoansService } from './modules/loans/loans.service';
import { LoansController } from './modules/loans/loans.controller';
import { InsuranceController } from './modules/insurance/insurance.controller';
import { CollectorsService } from './modules/collectors/collectors.service';
import { CollectorsController } from './modules/collectors/collectors.controller';
import { ReportsController } from './modules/reports/reports.controller';
import { PlatformController } from './modules/platform/platform.controller';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    ScheduleModule.forRoot(),
    JwtModule.register({
      global: true,
      secret: process.env.JWT_SECRET ?? 'awg-mfi-local-dev-secret-change-in-production',
      signOptions: { expiresIn: '2h' },
    }),
  ],
  controllers: [
    AuthController,
    BranchesController,
    SavingsProductsController,
    GoalsController,
    WalletController,
    LoansController,
    InsuranceController,
    CollectorsController,
    ReportsController,
    PlatformController,
  ],
  providers: [
    PrismaService,
    LedgerService,
    LoansService,
    CollectorsService,
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: BranchScopeGuard },
    { provide: APP_GUARD, useClass: PermissionsGuard },
  ],
})
export class AppModule {}
