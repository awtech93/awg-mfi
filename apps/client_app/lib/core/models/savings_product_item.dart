enum SavingsCompoundingFrequency {
  daily,
  monthly,
  quarterly,
  maturity;

  String get label => switch (this) {
        SavingsCompoundingFrequency.daily => 'Daily',
        SavingsCompoundingFrequency.monthly => 'Monthly',
        SavingsCompoundingFrequency.quarterly => 'Quarterly',
        SavingsCompoundingFrequency.maturity => 'At Maturity',
      };

  static SavingsCompoundingFrequency fromString(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'DAILY':
        return SavingsCompoundingFrequency.daily;
      case 'QUARTERLY':
        return SavingsCompoundingFrequency.quarterly;
      case 'MATURITY':
        return SavingsCompoundingFrequency.maturity;
      default:
        return SavingsCompoundingFrequency.monthly;
    }
  }
}

/// Represents an MFI Savings Product (replaces MutualFundProductItem).
/// Users browse these in **Savings Products** (replacing Markets) and link
/// one directly to their goal during the **Create Goal** wizard.
class SavingsProductItem {
  final String id;
  final String code;
  final String name;
  final String description;
  final String typeSlug;
  final String typeName;
  final String currency;
  final double annualInterestRate; // e.g., 5.5 = 5.5% p.a.
  final SavingsCompoundingFrequency compoundingFrequency;
  final String interestPayoutMode; // capitalized | paid_to_wallet
  final double minOpeningDeposit;
  final double minRecurringDeposit;
  final double minBalance;
  final double? maxBalance;
  final int lockInMonths; // 0 = flexible / instant access
  final int minTermMonths;
  final int maxTermMonths;
  final bool earlyWithdrawalAllowed;
  final double earlyWithdrawalPenaltyPct;
  final int noticePeriodDays;
  final double maintenanceFeeMonthly;
  final String liquidityLabel;
  final String? brochureUrl;
  final bool isActive;

  const SavingsProductItem({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.typeSlug,
    required this.typeName,
    this.currency = 'XAF',
    required this.annualInterestRate,
    this.compoundingFrequency = SavingsCompoundingFrequency.monthly,
    this.interestPayoutMode = 'capitalized',
    this.minOpeningDeposit = 0,
    this.minRecurringDeposit = 0,
    this.minBalance = 0,
    this.maxBalance,
    this.lockInMonths = 0,
    this.minTermMonths = 0,
    this.maxTermMonths = 120,
    this.earlyWithdrawalAllowed = true,
    this.earlyWithdrawalPenaltyPct = 0,
    this.noticePeriodDays = 0,
    this.maintenanceFeeMonthly = 0,
    this.liquidityLabel = 'Instant',
    this.brochureUrl,
    this.isActive = true,
  });

  bool get isLocked => lockInMonths > 0;
  double get monthlyNominalRatePct => annualInterestRate / 12.0;
  double get dailyNominalRatePct => annualInterestRate / 365.0;

  factory SavingsProductItem.fromJson(Map<String, dynamic> json) {
    final typeMap = json['type'];
    final typeSlug = typeMap is Map
        ? (typeMap['slug']?.toString() ?? 'flexible-savings')
        : (json['typeSlug']?.toString() ?? 'flexible-savings');
    final typeName = typeMap is Map
        ? (typeMap['name']?.toString() ?? 'Flexible Savings')
        : (json['typeName']?.toString() ?? 'Flexible Savings');
    double numOf(dynamic v, [double fb = 0]) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '') ?? fb;
    }

    return SavingsProductItem(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? 'SAV',
      name: json['name']?.toString() ?? 'Savings Product',
      description: json['description']?.toString() ?? '',
      typeSlug: typeSlug,
      typeName: typeName,
      currency: json['currency']?.toString() ?? 'XAF',
      annualInterestRate: numOf(json['annualInterestRate']),
      compoundingFrequency: SavingsCompoundingFrequency.fromString(
        json['compoundingFrequency']?.toString(),
      ),
      interestPayoutMode: json['interestPayoutMode']?.toString() ?? 'capitalized',
      minOpeningDeposit: numOf(json['minOpeningDeposit']),
      minRecurringDeposit: numOf(json['minRecurringDeposit']),
      minBalance: numOf(json['minBalance']),
      maxBalance: json['maxBalance'] != null ? numOf(json['maxBalance']) : null,
      lockInMonths: (json['lockInMonths'] as num?)?.toInt() ?? 0,
      minTermMonths: (json['minTermMonths'] as num?)?.toInt() ?? 0,
      maxTermMonths: (json['maxTermMonths'] as num?)?.toInt() ?? 120,
      earlyWithdrawalAllowed: json['earlyWithdrawalAllowed'] != false,
      earlyWithdrawalPenaltyPct: numOf(json['earlyWithdrawalPenaltyPct']),
      noticePeriodDays: (json['noticePeriodDays'] as num?)?.toInt() ?? 0,
      maintenanceFeeMonthly: numOf(json['maintenanceFeeMonthly']),
      liquidityLabel: json['liquidityLabel']?.toString() ??
          (((json['lockInMonths'] as num?)?.toInt() ?? 0) > 0
              ? 'Locked'
              : 'Instant'),
      brochureUrl: json['brochureUrl']?.toString(),
      isActive: json['isActive'] != false,
    );
  }
}

/// Default MFI savings catalog used for instant offline cold-start rendering
/// when the local on-premise API has not yet synced.
const List<SavingsProductItem> kDefaultMfiSavingsProducts = [
  SavingsProductItem(
    id: 'sav-flex',
    code: 'SAV-FLEX',
    name: 'Flexible Everyday Savings',
    description:
        'Liquid everyday savings account designed for emergencies and short-term goals with instant withdrawals and zero lock-in penalty.',
    typeSlug: 'flexible-savings',
    typeName: 'Flexible Savings',
    annualInterestRate: 3.5,
    compoundingFrequency: SavingsCompoundingFrequency.monthly,
    minOpeningDeposit: 5000,
    minRecurringDeposit: 1000,
    minBalance: 2000,
    lockInMonths: 0,
    earlyWithdrawalAllowed: true,
    earlyWithdrawalPenaltyPct: 0,
    noticePeriodDays: 0,
    liquidityLabel: 'Instant',
  ),
  SavingsProductItem(
    id: 'sav-goal',
    code: 'SAV-GOAL',
    name: 'Contractual Goal Savings',
    description:
        'Disciplined periodic savings product built for school fees, land, housing, business expansion, and family milestones with quarterly compounding.',
    typeSlug: 'goal-savings',
    typeName: 'Goal Savings',
    annualInterestRate: 5.5,
    compoundingFrequency: SavingsCompoundingFrequency.quarterly,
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
  ),
  SavingsProductItem(
    id: 'sav-dat',
    code: 'SAV-DAT',
    name: 'Term Deposit (DAT 6M+)',
    description:
        'High-yield fixed-term deposit locking your capital for 6 to 60 months to earn the highest MFI savings interest rate.',
    typeSlug: 'term-deposit',
    typeName: 'Term Deposit',
    annualInterestRate: 7.0,
    compoundingFrequency: SavingsCompoundingFrequency.maturity,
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
  ),
  SavingsProductItem(
    id: 'sav-tontine',
    code: 'SAV-TONTINE',
    name: 'Daily Micro-Savings (Tontine)',
    description:
        'Tailored for market traders and entrepreneurs contributing daily or weekly via our field daily collector network with daily compounding.',
    typeSlug: 'daily-micro-savings',
    typeName: 'Daily Micro-Savings',
    annualInterestRate: 4.5,
    compoundingFrequency: SavingsCompoundingFrequency.daily,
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
  ),
];
