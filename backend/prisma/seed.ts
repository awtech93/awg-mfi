import { PrismaClient, CompoundingFrequency, InterestPayoutMode, LoanCollateralMode, StaffScope, UserType, KycStatus, LedgerAccountType } from '@prisma/client';
import * as bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  const passwordHash = await bcrypt.hash('Password123!', 10);

  // 1. Branches: HQ + Douala Akwa + Yaoundé Bastos
  const hq = await prisma.branch.upsert({
    where: { code: 'HQ-00' },
    update: {},
    create: {
      code: 'HQ-00',
      name: 'Alpha Wolf MFI Headquarters',
      region: 'Littoral',
      city: 'Douala',
      address: 'Boulevard de la Liberté, Bonanjo',
      phone: '+237 233 40 00 00',
      email: 'hq@alphawolfmfi.local',
      isHeadquarters: true,
      vaultCashLimit: 500000000,
      loanApprovalLimit: 50000000,
    },
  });

  const dla = await prisma.branch.upsert({
    where: { code: 'DLA-01' },
    update: {},
    create: {
      code: 'DLA-01',
      name: 'Douala Akwa Branch',
      region: 'Littoral',
      city: 'Douala',
      address: 'Rue Castelnau, Akwa',
      phone: '+237 233 42 10 00',
      email: 'akwa@alphawolfmfi.local',
      isHeadquarters: false,
      vaultCashLimit: 60000000,
      loanApprovalLimit: 2000000,
    },
  });

  const yde = await prisma.branch.upsert({
    where: { code: 'YDE-02' },
    update: {},
    create: {
      code: 'YDE-02',
      name: 'Yaoundé Bastos Branch',
      region: 'Centre',
      city: 'Yaoundé',
      address: 'Avenue Jean-Paul II, Bastos',
      phone: '+237 222 21 55 00',
      email: 'bastos@alphawolfmfi.local',
      isHeadquarters: false,
      vaultCashLimit: 50000000,
      loanApprovalLimit: 1500000,
    },
  });

  // 2. Roles
  const hqRole = await prisma.role.upsert({
    where: { slug: 'hq_super_admin' },
    update: {},
    create: {
      slug: 'hq_super_admin',
      name: 'HQ Super Admin',
      description: 'Full access across all branches, treasury, product studio, and credit committee',
      isHqOnly: true,
      permissions: ['*'],
    },
  });

  const branchManagerRole = await prisma.role.upsert({
    where: { slug: 'branch_manager' },
    update: {},
    create: {
      slug: 'branch_manager',
      name: 'Branch Manager',
      description: 'Full operational oversight strictly within assigned branch',
      isHqOnly: false,
      permissions: ['clients:read', 'clients:write', 'pos:execute', 'loans:approve_branch', 'collectors:reconcile', 'reports:branch'],
    },
  });

  // 3. Double-Entry Core Accounts
  const ledgerSeeds = [
    { code: '1000-HQ-VAULT', name: 'HQ Master Vault', accountType: LedgerAccountType.BRANCH_VAULT, branchId: hq.id, balance: 150000000 },
    { code: '1001-DLA-VAULT', name: 'Douala Akwa Branch Vault', accountType: LedgerAccountType.BRANCH_VAULT, branchId: dla.id, balance: 28500000 },
    { code: '1002-YDE-VAULT', name: 'Yaoundé Bastos Branch Vault', accountType: LedgerAccountType.BRANCH_VAULT, branchId: yde.id, balance: 21400000 },
    { code: '1100-OPS-FLOAT', name: 'Digital Operations Float', accountType: LedgerAccountType.OPERATIONS_FLOAT, branchId: hq.id, balance: 18000000 },
    { code: '1900-IB-CLEARING', name: 'Inter-Branch Clearing Account', accountType: LedgerAccountType.INTER_BRANCH_CLEARING, branchId: null, balance: 0 },
    { code: '2000-CLIENT-CUSTODY', name: 'Client Savings & Wallet Custody', accountType: LedgerAccountType.CLIENT_CUSTODY, branchId: null, balance: 0 },
    { code: '1200-LOAN-PORTFOLIO', name: 'Loan Portfolio Principal', accountType: LedgerAccountType.LOAN_PORTFOLIO, branchId: null, balance: 0 },
    { code: '4000-MFI-REVENUE', name: 'MFI Earned Revenue (Fees & Interest)', accountType: LedgerAccountType.MFI_REVENUE, branchId: null, balance: 0 },
    { code: '5000-INT-EXPENSE', name: 'Savings Interest Expense', accountType: LedgerAccountType.INTEREST_EXPENSE, branchId: null, balance: 0 },
  ];
  for (const acc of ledgerSeeds) {
    await prisma.ledgerAccount.upsert({
      where: { code: acc.code },
      update: {},
      create: { ...acc, currency: 'XAF' },
    });
  }

  // 4. Staff Users (HQ + Douala Branch + Yaoundé Branch)
  const hqAdmin = await prisma.user.upsert({
    where: { email: 'hq@alphawolfmfi.local' },
    update: {},
    create: {
      email: 'hq@alphawolfmfi.local',
      phone: '+237690000001',
      passwordHash,
      fullName: 'Dr. Samuel Ndi (HQ)',
      userType: UserType.STAFF,
      homeBranchId: hq.id,
      kycStatus: KycStatus.VERIFIED,
    },
  });
  await prisma.staffBranchAssignment.upsert({
    where: { userId_roleId_branchId: { userId: hqAdmin.id, roleId: hqRole.id, branchId: hq.id } },
    update: {},
    create: { userId: hqAdmin.id, roleId: hqRole.id, scope: StaffScope.HQ, branchId: hq.id },
  });

  const dlaAdmin = await prisma.user.upsert({
    where: { email: 'douala@alphawolfmfi.local' },
    update: {},
    create: {
      email: 'douala@alphawolfmfi.local',
      phone: '+237690000002',
      passwordHash,
      fullName: 'Marie Eyenga (Douala)',
      userType: UserType.STAFF,
      homeBranchId: dla.id,
      kycStatus: KycStatus.VERIFIED,
    },
  });
  await prisma.staffBranchAssignment.upsert({
    where: { userId_roleId_branchId: { userId: dlaAdmin.id, roleId: branchManagerRole.id, branchId: dla.id } },
    update: {},
    create: { userId: dlaAdmin.id, roleId: branchManagerRole.id, scope: StaffScope.BRANCH, branchId: dla.id },
  });

  const ydeAdmin = await prisma.user.upsert({
    where: { email: 'yaounde@alphawolfmfi.local' },
    update: {},
    create: {
      email: 'yaounde@alphawolfmfi.local',
      phone: '+237690000003',
      passwordHash,
      fullName: 'Paul Mbarga (Yaoundé)',
      userType: UserType.STAFF,
      homeBranchId: yde.id,
      kycStatus: KycStatus.VERIFIED,
    },
  });
  await prisma.staffBranchAssignment.upsert({
    where: { userId_roleId_branchId: { userId: ydeAdmin.id, roleId: branchManagerRole.id, branchId: yde.id } },
    update: {},
    create: { userId: ydeAdmin.id, roleId: branchManagerRole.id, scope: StaffScope.BRANCH, branchId: yde.id },
  });

  // 5. Savings Product Types & 4 MFI Savings Products (replaces Investment Markets)
  const flexibleType = await prisma.savingsProductType.upsert({
    where: { slug: 'flexible-savings' },
    update: {},
    create: { slug: 'flexible-savings', name: 'Flexible Savings', description: 'Withdraw anytime with daily liquidity' },
  });
  const termType = await prisma.savingsProductType.upsert({
    where: { slug: 'term-deposit' },
    update: {},
    create: { slug: 'term-deposit', name: 'Term Deposit (DAT)', description: 'Higher fixed yield locked until maturity' },
  });
  const goalType = await prisma.savingsProductType.upsert({
    where: { slug: 'goal-savings' },
    update: {},
    create: { slug: 'goal-savings', name: 'Contractual Goal Savings', description: 'Scheduled deposits with bonus interest' },
  });
  const microType = await prisma.savingsProductType.upsert({
    where: { slug: 'daily-micro-savings' },
    update: {},
    create: { slug: 'daily-micro-savings', name: 'Daily Micro-Savings', description: 'Field collector tontine & market savings' },
  });

  const savingsProducts = [
    {
      code: 'SAV-FLEX',
      name: 'Flexible Everyday Savings',
      typeId: flexibleType.id,
      description: 'Liquid everyday savings account designed for emergencies and short-term goals with instant withdrawals.',
      annualInterestRate: 3.5,
      compoundingFrequency: CompoundingFrequency.MONTHLY,
      interestPayoutMode: InterestPayoutMode.CAPITALIZED,
      minOpeningDeposit: 5000,
      minRecurringDeposit: 1000,
      minBalance: 2000,
      lockInMonths: 0,
      minTermMonths: 0,
      maxTermMonths: 120,
      earlyWithdrawalAllowed: true,
      earlyWithdrawalPenaltyPct: 0,
      noticePeriodDays: 0,
      liquidityLabel: 'Instant',
    },
    {
      code: 'SAV-DAT',
      name: 'Term Deposit (DAT 12M+)',
      typeId: termType.id,
      description: 'High-yield fixed-term deposit locking funds for 6 to 60 months for maximum MFI interest.',
      annualInterestRate: 7.0,
      compoundingFrequency: CompoundingFrequency.MATURITY,
      interestPayoutMode: InterestPayoutMode.CAPITALIZED,
      minOpeningDeposit: 100000,
      minRecurringDeposit: 0,
      minBalance: 100000,
      lockInMonths: 6,
      minTermMonths: 6,
      maxTermMonths: 60,
      earlyWithdrawalAllowed: true,
      earlyWithdrawalPenaltyPct: 2.5,
      noticePeriodDays: 14,
      liquidityLabel: 'Locked (6M+)',
    },
    {
      code: 'SAV-GOAL',
      name: 'Contractual Goal Savings',
      typeId: goalType.id,
      description: 'Disciplined monthly savings product crafted for education, housing, business expansion, and family milestones.',
      annualInterestRate: 5.5,
      compoundingFrequency: CompoundingFrequency.QUARTERLY,
      interestPayoutMode: InterestPayoutMode.CAPITALIZED,
      minOpeningDeposit: 10000,
      minRecurringDeposit: 5000,
      minBalance: 5000,
      lockInMonths: 3,
      minTermMonths: 3,
      maxTermMonths: 120,
      earlyWithdrawalAllowed: true,
      earlyWithdrawalPenaltyPct: 1.0,
      noticePeriodDays: 3,
      liquidityLabel: '3-Day Notice',
    },
    {
      code: 'SAV-TONTINE',
      name: 'Daily Micro-Savings (Tontine)',
      typeId: microType.id,
      description: 'Tailored for traders and entrepreneurs saving daily or weekly via our field collector network.',
      annualInterestRate: 4.5,
      compoundingFrequency: CompoundingFrequency.DAILY,
      interestPayoutMode: InterestPayoutMode.CAPITALIZED,
      minOpeningDeposit: 1000,
      minRecurringDeposit: 500,
      minBalance: 1000,
      lockInMonths: 1,
      minTermMonths: 1,
      maxTermMonths: 36,
      earlyWithdrawalAllowed: true,
      earlyWithdrawalPenaltyPct: 0.5,
      noticePeriodDays: 1,
      liquidityLabel: '1-Day Notice',
    },
  ];
  for (const sp of savingsProducts) {
    await prisma.savingsProduct.upsert({
      where: { code: sp.code },
      update: {},
      create: { ...sp, currency: 'XAF' },
    });
  }

  // 6. Goal Categories
  const categories = [
    { slug: 'emergency', name: 'Emergency Fund', icon: 'shield-check' },
    { slug: 'business', name: 'Business & Trade', icon: 'rocket' },
    { slug: 'agriculture', name: 'Agriculture', icon: 'sprout' },
    { slug: 'education', name: 'Education', icon: 'graduation-cap' },
    { slug: 'home', name: 'Home & Land', icon: 'home' },
    { slug: 'vehicle', name: 'Equipment & Vehicle', icon: 'car' },
    { slug: 'family', name: 'Family Event', icon: 'users' },
    { slug: 'general', name: 'General Savings', icon: 'piggy-bank' },
  ];
  for (const c of categories) {
    await prisma.goalCategory.upsert({ where: { slug: c.slug }, update: {}, create: c });
  }

  // 7. Loan Products
  await prisma.loanProduct.upsert({
    where: { code: 'LN-SAV-80' },
    update: {},
    create: {
      code: 'LN-SAV-80',
      name: 'Savings Goal-Backed Loan',
      category: 'Portfolio',
      description: 'Borrow up to 80% of your linked savings goal balance without breaking your term deposit.',
      collateralMode: LoanCollateralMode.PORTFOLIO_BACKED,
      maxLtvPercentage: 80,
      annualInterestRate: 11.5,
      underwritingFeePct: 1.5,
      minLoanAmount: 25000,
      maxLoanAmount: 10000000,
      termMonthsList: [3, 6, 12, 24],
    },
  });
  await prisma.loanProduct.upsert({
    where: { code: 'LN-MICRO' },
    update: {},
    create: {
      code: 'LN-MICRO',
      name: 'Small Business Micro-Credit',
      category: 'Business',
      description: 'Working capital financing for registered merchants and daily savers.',
      collateralMode: LoanCollateralMode.UNSECURED,
      maxLtvPercentage: 0,
      annualInterestRate: 16.0,
      underwritingFeePct: 2.0,
      minLoanAmount: 50000,
      maxLoanAmount: 5000000,
      termMonthsList: [3, 6, 12, 18],
    },
  });

  // 8. Insurance Products
  await prisma.insuranceProduct.upsert({
    where: { code: 'INS-HEALTH' },
    update: {},
    create: {
      code: 'INS-HEALTH',
      name: 'Family Health Shield',
      category: 'Health',
      insurerName: 'NSIA Assurances Cameroun',
      description: 'Hospitalization, consultations, pharmacy, and maternity cover for MFI members.',
      annualPremium: 72000,
      coverageAmount: 2500000,
      installmentsCount: 12,
    },
  });
  await prisma.insuranceProduct.upsert({
    where: { code: 'INS-CREDIT-LIFE' },
    update: {},
    create: {
      code: 'INS-CREDIT-LIFE',
      name: 'Credit Life & Savings Protection',
      category: 'Life',
      insurerName: 'AXA Cameroun',
      description: 'Protects your family by settling outstanding MFI loans and doubling goal savings.',
      annualPremium: 36000,
      coverageAmount: 5000000,
      installmentsCount: 12,
    },
  });

  // 9. Collector Zone + Collector (Douala Akwa)
  const zoneAkwa = await prisma.collectorZone.upsert({
    where: { branchId_code: { branchId: dla.id, code: 'AKWA-N' } },
    update: {},
    create: { branchId: dla.id, code: 'AKWA-N', name: 'Akwa Market North', description: 'Main commercial market strip' },
  });
  const collectorUser = await prisma.user.upsert({
    where: { email: 'collector.dla@alphawolfmfi.local' },
    update: {},
    create: {
      email: 'collector.dla@alphawolfmfi.local',
      phone: '+237690000010',
      passwordHash,
      fullName: 'Jean-Baptiste Fotso',
      userType: UserType.COLLECTOR,
      homeBranchId: dla.id,
      kycStatus: KycStatus.VERIFIED,
    },
  });
  await prisma.collectorProfile.upsert({
    where: { userId: collectorUser.id },
    update: {},
    create: {
      userId: collectorUser.id,
      branchId: dla.id,
      zoneId: zoneAkwa.id,
      collectorCode: 'COL-DLA-01',
      dailyFloatLimit: 1500000,
      cashInHand: 0,
      commissionRatePct: 1.5,
    },
  });

  // 10. Demo Client (Douala Akwa)
  const clientUser = await prisma.user.upsert({
    where: { email: 'client@alphawolfmfi.local' },
    update: {},
    create: {
      email: 'client@alphawolfmfi.local',
      phone: '+237677112233',
      passwordHash,
      fullName: 'Amina Bello',
      userType: UserType.CLIENT,
      homeBranchId: dla.id,
      kycStatus: KycStatus.VERIFIED,
      clientCode: 'MFI-DLA-0001',
    },
  });
  await prisma.wallet.upsert({
    where: { userId: clientUser.id },
    update: {},
    create: { userId: clientUser.id, currency: 'XAF', availableBalance: 350000 },
  });

  console.log('Seed completed: HQ + 2 branches, 4 savings products, loan/insurance products, staff, collector, and client.');
}

main()
  .catch((err) => {
    console.error(err);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
