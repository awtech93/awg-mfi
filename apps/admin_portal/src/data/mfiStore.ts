export type StaffScope = 'HQ' | 'BRANCH';

export interface StaffSession {
  userId: string;
  fullName: string;
  email: string;
  roleLabel: string;
  scope: StaffScope;
  branchId: string | null; // null = HQ (all branches)
  branchCode: string;
}

export interface BranchRecord {
  id: string;
  code: string;
  name: string;
  region: string;
  city: string;
  isHeadquarters: boolean;
  vaultBalance: number;
  vaultCashLimit: number;
  loanApprovalLimit: number;
  savingsMobilized: number;
  loanPortfolio: number;
  par30Pct: number;
  activeClients: number;
}

export interface SavingsProductRecord {
  id: string;
  code: string;
  name: string;
  type: string;
  annualRatePct: number;
  compounding: 'DAILY' | 'MONTHLY' | 'QUARTERLY' | 'MATURITY';
  minOpeningDeposit: number;
  lockInMonths: number;
  earlyPenaltyPct: number;
  active: boolean;
}

export interface ClientRecord {
  id: string;
  clientCode: string;
  fullName: string;
  phone: string;
  branchId: string;
  kycStatus: 'VERIFIED' | 'PENDING';
  walletBalance: number;
  totalGoalSavings: number;
  goalsCount: number;
}

export interface CollectorRecord {
  id: string;
  code: string;
  fullName: string;
  branchId: string;
  zone: string;
  cashInHand: number;
  dailyFloatLimit: number;
  eodStatus: 'OPEN' | 'SUBMITTED' | 'VERIFIED' | 'VARIANCE_FLAGGED';
  expectedCash: number;
  countedCash?: number;
}

export interface LoanRecord {
  id: string;
  clientName: string;
  branchId: string;
  productName: string;
  amount: number;
  outstanding: number;
  daysPastDue: number;
  status: 'PENDING_BRANCH' | 'PENDING_HQ_COMMITTEE' | 'ACTIVE' | 'REPAID';
}

export interface InsuranceRecord {
  id: string;
  policyNumber: string;
  clientName: string;
  branchId: string;
  productName: string;
  coverage: number;
  status: 'ACTIVE' | 'PENDING_ACTIVATION';
  claimPendingAmount?: number;
}

export interface LedgerAccountRecord {
  code: string;
  name: string;
  type: string;
  branchId: string | null;
  balance: number;
}

export const DEMO_USERS: StaffSession[] = [
  {
    userId: 'hq-1',
    fullName: 'Dr. Samuel Ndi',
    email: 'hq@alphawolfmfi.local',
    roleLabel: 'HQ Super Admin',
    scope: 'HQ',
    branchId: null,
    branchCode: 'HQ-00',
  },
  {
    userId: 'dla-1',
    fullName: 'Marie Eyenga',
    email: 'douala@alphawolfmfi.local',
    roleLabel: 'Branch Manager',
    scope: 'BRANCH',
    branchId: 'branch-dla',
    branchCode: 'DLA-01',
  },
  {
    userId: 'yde-1',
    fullName: 'Paul Mbarga',
    email: 'yaounde@alphawolfmfi.local',
    roleLabel: 'Branch Manager',
    scope: 'BRANCH',
    branchId: 'branch-yde',
    branchCode: 'YDE-02',
  },
];

export const INITIAL_BRANCHES: BranchRecord[] = [
  {
    id: 'branch-dla',
    code: 'DLA-01',
    name: 'Douala Akwa Branch',
    region: 'Littoral',
    city: 'Douala',
    isHeadquarters: false,
    vaultBalance: 28500000,
    vaultCashLimit: 60000000,
    loanApprovalLimit: 2000000,
    savingsMobilized: 142800000,
    loanPortfolio: 86400000,
    par30Pct: 2.1,
    activeClients: 1420,
  },
  {
    id: 'branch-yde',
    code: 'YDE-02',
    name: 'Yaoundé Bastos Branch',
    region: 'Centre',
    city: 'Yaoundé',
    isHeadquarters: false,
    vaultBalance: 21400000,
    vaultCashLimit: 50000000,
    loanApprovalLimit: 1500000,
    savingsMobilized: 108500000,
    loanPortfolio: 62900000,
    par30Pct: 3.4,
    activeClients: 980,
  },
];

export const INITIAL_SAVINGS_PRODUCTS: SavingsProductRecord[] = [
  {
    id: 'sp-flex',
    code: 'SAV-FLEX',
    name: 'Flexible Everyday Savings',
    type: 'Flexible Savings',
    annualRatePct: 3.5,
    compounding: 'MONTHLY',
    minOpeningDeposit: 5000,
    lockInMonths: 0,
    earlyPenaltyPct: 0,
    active: true,
  },
  {
    id: 'sp-goal',
    code: 'SAV-GOAL',
    name: 'Contractual Goal Savings',
    type: 'Goal Savings',
    annualRatePct: 5.5,
    compounding: 'QUARTERLY',
    minOpeningDeposit: 10000,
    lockInMonths: 3,
    earlyPenaltyPct: 1.0,
    active: true,
  },
  {
    id: 'sp-dat',
    code: 'SAV-DAT',
    name: 'Term Deposit (DAT 6M+)',
    type: 'Term Deposit',
    annualRatePct: 7.0,
    compounding: 'MATURITY',
    minOpeningDeposit: 100000,
    lockInMonths: 6,
    earlyPenaltyPct: 2.5,
    active: true,
  },
  {
    id: 'sp-tontine',
    code: 'SAV-TONTINE',
    name: 'Daily Micro-Savings (Tontine)',
    type: 'Daily Micro-Savings',
    annualRatePct: 4.5,
    compounding: 'DAILY',
    minOpeningDeposit: 1000,
    lockInMonths: 1,
    earlyPenaltyPct: 0.5,
    active: true,
  },
];

export const INITIAL_CLIENTS: ClientRecord[] = [
  { id: 'c1', clientCode: 'MFI-DLA-0001', fullName: 'Amina Bello', phone: '+237 677 11 22 33', branchId: 'branch-dla', kycStatus: 'VERIFIED', walletBalance: 350000, totalGoalSavings: 1109150, goalsCount: 3 },
  { id: 'c2', clientCode: 'MFI-DLA-0002', fullName: 'Eric Kamdem', phone: '+237 699 44 12 88', branchId: 'branch-dla', kycStatus: 'PENDING', walletBalance: 85000, totalGoalSavings: 420000, goalsCount: 2 },
  { id: 'c3', clientCode: 'MFI-YDE-0001', fullName: 'Chantal Mballa', phone: '+237 675 30 91 20', branchId: 'branch-yde', kycStatus: 'VERIFIED', walletBalance: 220000, totalGoalSavings: 890000, goalsCount: 2 },
  { id: 'c4', clientCode: 'MFI-YDE-0002', fullName: 'Ousmane Aliou', phone: '+237 690 88 15 41', branchId: 'branch-yde', kycStatus: 'VERIFIED', walletBalance: 145000, totalGoalSavings: 615000, goalsCount: 1 },
];

export const INITIAL_COLLECTORS: CollectorRecord[] = [
  { id: 'col1', code: 'COL-DLA-01', fullName: 'Jean-Baptiste Fotso', branchId: 'branch-dla', zone: 'Akwa Market North', cashInHand: 485000, dailyFloatLimit: 1500000, eodStatus: 'SUBMITTED', expectedCash: 485000 },
  { id: 'col2', code: 'COL-DLA-02', fullName: 'Sandrine Tchoumi', branchId: 'branch-dla', zone: 'Bonabéri Central', cashInHand: 310000, dailyFloatLimit: 1200000, eodStatus: 'OPEN', expectedCash: 310000 },
  { id: 'col3', code: 'COL-YDE-01', fullName: 'Michel Atangana', branchId: 'branch-yde', zone: 'Mokolo Market', cashInHand: 620000, dailyFloatLimit: 1500000, eodStatus: 'SUBMITTED', expectedCash: 620000 },
];

export const INITIAL_LOANS: LoanRecord[] = [
  { id: 'l1', clientName: 'Amina Bello', branchId: 'branch-dla', productName: 'Savings Goal-Backed Loan', amount: 120000, outstanding: 84600, daysPastDue: 0, status: 'ACTIVE' },
  { id: 'l2', clientName: 'Eric Kamdem', branchId: 'branch-dla', productName: 'Small Business Micro-Credit', amount: 1500000, outstanding: 1500000, daysPastDue: 0, status: 'PENDING_BRANCH' },
  { id: 'l3', clientName: 'Chantal Mballa', branchId: 'branch-yde', productName: 'Small Business Micro-Credit', amount: 3500000, outstanding: 3500000, daysPastDue: 0, status: 'PENDING_HQ_COMMITTEE' },
  { id: 'l4', clientName: 'Ousmane Aliou', branchId: 'branch-yde', productName: 'Savings Goal-Backed Loan', amount: 450000, outstanding: 290000, daysPastDue: 34, status: 'ACTIVE' },
];

export const INITIAL_INSURANCE: InsuranceRecord[] = [
  { id: 'i1', policyNumber: 'POL-2026-4410', clientName: 'Amina Bello', branchId: 'branch-dla', productName: 'Family Health Shield', coverage: 2500000, status: 'ACTIVE', claimPendingAmount: 25000 },
  { id: 'i2', policyNumber: 'POL-2026-5102', clientName: 'Chantal Mballa', branchId: 'branch-yde', productName: 'Credit Life & Savings Protection', coverage: 5000000, status: 'ACTIVE' },
];

export const INITIAL_LEDGER: LedgerAccountRecord[] = [
  { code: '1000-HQ-VAULT', name: 'HQ Master Vault', type: 'BRANCH_VAULT', branchId: null, balance: 150000000 },
  { code: '1001-DLA-VAULT', name: 'Douala Akwa Branch Vault', type: 'BRANCH_VAULT', branchId: 'branch-dla', balance: 28500000 },
  { code: '1002-YDE-VAULT', name: 'Yaoundé Bastos Branch Vault', type: 'BRANCH_VAULT', branchId: 'branch-yde', balance: 21400000 },
  { code: '1100-OPS-FLOAT', name: 'Digital Operations Float', type: 'OPERATIONS_FLOAT', branchId: null, balance: 18000000 },
  { code: '1900-IB-CLEARING', name: 'Inter-Branch Clearing Account', type: 'INTER_BRANCH_CLEARING', branchId: null, balance: 0 },
  { code: '2000-CLIENT-CUSTODY', name: 'Client Savings & Wallet Custody', type: 'CLIENT_CUSTODY', branchId: null, balance: -251300000 },
  { code: '4000-MFI-REVENUE', name: 'MFI Earned Revenue (Fees & Interest)', type: 'MFI_REVENUE', branchId: null, balance: -14820000 },
];

export function fmtXaf(n: number): string {
  return `${Math.round(n).toLocaleString('en-US')} FCFA`;
}
