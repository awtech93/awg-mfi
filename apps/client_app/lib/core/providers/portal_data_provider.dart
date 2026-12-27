import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../cache/local_cache_service.dart';
import '../config/app_branding.dart';
import '../models/savings_product_item.dart';
import '../network/mfi_api_client.dart';
import '../services/push_notification_service.dart';
import '../../features/goals/domain/savings_compounding_engine.dart';

export '../models/savings_product_item.dart';

const _uuid = Uuid();

final mfiApiClientProvider = Provider<MfiApiClient>((ref) => MfiApiClient());

final pushNotificationServiceProvider = Provider<PushNotificationService>(
  (ref) => PushNotificationService(),
);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(LocalCacheService.getPreferredThemeMode());

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    await LocalCacheService.setPreferredThemeMode(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await LocalCacheService.setPreferredThemeMode(mode);
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class MfiBranchItem {
  final String id;
  final String code;
  final String name;
  final String city;
  final String region;
  final String phone;
  final String address;

  const MfiBranchItem({
    required this.id,
    required this.code,
    required this.name,
    required this.city,
    required this.region,
    this.phone = '',
    this.address = '',
  });

  factory MfiBranchItem.fromJson(Map<String, dynamic> j) => MfiBranchItem(
        id: j['id']?.toString() ?? '',
        code: j['code']?.toString() ?? 'DLA-01',
        name: j['name']?.toString() ?? 'Douala Akwa Branch',
        city: j['city']?.toString() ?? 'Douala',
        region: j['region']?.toString() ?? 'Littoral',
        phone: j['phone']?.toString() ?? '',
        address: j['address']?.toString() ?? '',
      );
}

const List<MfiBranchItem> kDefaultBranches = [
  MfiBranchItem(
    id: 'branch-dla',
    code: 'DLA-01',
    name: 'Douala Akwa Branch',
    city: 'Douala',
    region: 'Littoral',
    phone: '+237 233 42 10 00',
    address: 'Rue Castelnau, Akwa',
  ),
  MfiBranchItem(
    id: 'branch-yde',
    code: 'YDE-02',
    name: 'Yaoundé Bastos Branch',
    city: 'Yaoundé',
    region: 'Centre',
    phone: '+237 222 21 55 00',
    address: 'Avenue Jean-Paul II, Bastos',
  ),
];

class GoalCategoryItem {
  final String id;
  final String slug;
  final String name;
  final String icon;

  const GoalCategoryItem({
    required this.id,
    required this.slug,
    required this.name,
    required this.icon,
  });
}

const List<GoalCategoryItem> kDefaultGoalCategories = [
  GoalCategoryItem(id: 'cat-emergency', slug: 'emergency', name: 'Emergency Fund', icon: 'shield-check'),
  GoalCategoryItem(id: 'cat-business', slug: 'business', name: 'Business & Trade', icon: 'rocket'),
  GoalCategoryItem(id: 'cat-agriculture', slug: 'agriculture', name: 'Agriculture', icon: 'sprout'),
  GoalCategoryItem(id: 'cat-education', slug: 'education', name: 'Education', icon: 'graduation-cap'),
  GoalCategoryItem(id: 'cat-home', slug: 'home', name: 'Home & Land', icon: 'home'),
  GoalCategoryItem(id: 'cat-vehicle', slug: 'vehicle', name: 'Equipment & Vehicle', icon: 'car'),
  GoalCategoryItem(id: 'cat-family', slug: 'family', name: 'Family Event', icon: 'users'),
  GoalCategoryItem(id: 'cat-general', slug: 'general', name: 'General Savings', icon: 'piggy-bank'),
];

class ClientProfile {
  final String id;
  final String email;
  final String fullName;
  final String phone;
  final String clientCode;
  final String kycStatus;
  final MfiBranchItem homeBranch;

  const ClientProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.clientCode,
    required this.kycStatus,
    required this.homeBranch,
  });

  String get currency => MfiPartnerBranding.active.currency;

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : 'Member';
  }

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'AW';
    if (parts.length == 1) return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class ClientWallet {
  final double availableBalance;
  final double pendingDeposit;
  final double pendingWithdrawal;
  final double pendingGoalDeposit;
  final String currency;
  final String qrPayload;

  const ClientWallet({
    required this.availableBalance,
    this.pendingDeposit = 0,
    this.pendingWithdrawal = 0,
    this.pendingGoalDeposit = 0,
    this.currency = 'XAF',
    this.qrPayload = '',
  });

  ClientWallet copyWith({
    double? availableBalance,
    double? pendingDeposit,
    double? pendingWithdrawal,
    double? pendingGoalDeposit,
  }) =>
      ClientWallet(
        availableBalance: availableBalance ?? this.availableBalance,
        pendingDeposit: pendingDeposit ?? this.pendingDeposit,
        pendingWithdrawal: pendingWithdrawal ?? this.pendingWithdrawal,
        pendingGoalDeposit: pendingGoalDeposit ?? this.pendingGoalDeposit,
        currency: currency,
        qrPayload: qrPayload,
      );
}

class WalletTxnItem {
  final String id;
  final String type; // deposit | withdrawal | goal_deposit | goal_withdrawal | loan_disbursement | loan_repayment
  final String channel;
  final double amount;
  final double feeAmount;
  final String status;
  final String reference;
  final String description;
  final DateTime createdAt;

  const WalletTxnItem({
    required this.id,
    required this.type,
    required this.channel,
    required this.amount,
    this.feeAmount = 0,
    this.status = 'completed',
    required this.reference,
    required this.description,
    required this.createdAt,
  });

  bool get isCredit =>
      type == 'deposit' || type == 'goal_withdrawal' || type == 'loan_disbursement';
}

class GoalTxnItem {
  final String id;
  final String type; // deposit | withdrawal | interest
  final double amount;
  final double penaltyAmount;
  final String channel;
  final String note;
  final DateTime createdAt;

  const GoalTxnItem({
    required this.id,
    required this.type,
    required this.amount,
    this.penaltyAmount = 0,
    this.channel = 'wallet',
    this.note = '',
    required this.createdAt,
  });
}

class GoalMemberItem {
  final String userId;
  final String fullName;
  final String role;
  final double contributedAmount;
  final double ownershipPct;

  const GoalMemberItem({
    required this.userId,
    required this.fullName,
    required this.role,
    required this.contributedAmount,
    required this.ownershipPct,
  });

  String get initial => fullName.isNotEmpty ? fullName[0].toUpperCase() : 'M';
}

class SavingsGoal {
  final String id;
  final String title;
  final String description;
  final String categoryId;
  final String categoryName;
  final String categoryIcon;
  final String savingsProductId;
  final String savingsProductName;
  final String savingsProductCode;
  final String savingsTypeName;
  final double annualInterestRate;
  final int lockInMonths;
  final double targetAmount;
  final double currentPrincipal;
  final double accruedInterest;
  final double totalDeposits;
  final double totalWithdrawals;
  final double frozenAsCollateral;
  final double recurringAmount;
  final String recurringFrequency; // daily | weekly | biweekly | monthly
  final DateTime createdAt;
  final DateTime targetDate;
  final DateTime? maturityDate;
  final bool isGroupGoal;
  final String withdrawalPolicy; // creator_only | majority_vote | unanimous
  final int voteApprovalThreshold;
  final List<GoalMemberItem> members;
  final List<GoalTxnItem> transactions;
  final bool isCompleted;

  const SavingsGoal({
    required this.id,
    required this.title,
    this.description = '',
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.savingsProductId,
    required this.savingsProductName,
    required this.savingsProductCode,
    required this.savingsTypeName,
    required this.annualInterestRate,
    this.lockInMonths = 0,
    required this.targetAmount,
    required this.currentPrincipal,
    this.accruedInterest = 0,
    this.totalDeposits = 0,
    this.totalWithdrawals = 0,
    this.frozenAsCollateral = 0,
    this.recurringAmount = 0,
    this.recurringFrequency = 'monthly',
    required this.createdAt,
    required this.targetDate,
    this.maturityDate,
    this.isGroupGoal = false,
    this.withdrawalPolicy = 'creator_only',
    this.voteApprovalThreshold = 50,
    this.members = const [],
    this.transactions = const [],
    this.isCompleted = false,
  });

  double get totalBalance => currentPrincipal + accruedInterest;
  double get availableToWithdraw => math.max(0, totalBalance - frozenAsCollateral);
  double get progressPct =>
      targetAmount > 0 ? (totalBalance / targetAmount * 100).clamp(0, 100) : 0;

  int get monthsRemaining {
    final days = targetDate.difference(DateTime.now()).inDays;
    return math.max(0, (days / 30.4375).ceil());
  }

  String get onTrackStatus => SavingsCompoundingEngine.computeOnTrackStatus(
        currentBalance: totalBalance,
        targetAmount: targetAmount,
        createdAt: createdAt,
        targetDate: targetDate,
      );

  SavingsGoal copyWith({
    String? title,
    String? description,
    double? targetAmount,
    double? currentPrincipal,
    double? accruedInterest,
    double? totalDeposits,
    double? totalWithdrawals,
    double? frozenAsCollateral,
    double? recurringAmount,
    String? recurringFrequency,
    DateTime? targetDate,
    List<GoalTxnItem>? transactions,
    bool? isCompleted,
  }) =>
      SavingsGoal(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        categoryId: categoryId,
        categoryName: categoryName,
        categoryIcon: categoryIcon,
        savingsProductId: savingsProductId,
        savingsProductName: savingsProductName,
        savingsProductCode: savingsProductCode,
        savingsTypeName: savingsTypeName,
        annualInterestRate: annualInterestRate,
        lockInMonths: lockInMonths,
        targetAmount: targetAmount ?? this.targetAmount,
        currentPrincipal: currentPrincipal ?? this.currentPrincipal,
        accruedInterest: accruedInterest ?? this.accruedInterest,
        totalDeposits: totalDeposits ?? this.totalDeposits,
        totalWithdrawals: totalWithdrawals ?? this.totalWithdrawals,
        frozenAsCollateral: frozenAsCollateral ?? this.frozenAsCollateral,
        recurringAmount: recurringAmount ?? this.recurringAmount,
        recurringFrequency: recurringFrequency ?? this.recurringFrequency,
        createdAt: createdAt,
        targetDate: targetDate ?? this.targetDate,
        maturityDate: maturityDate,
        isGroupGoal: isGroupGoal,
        withdrawalPolicy: withdrawalPolicy,
        voteApprovalThreshold: voteApprovalThreshold,
        members: members,
        transactions: transactions ?? this.transactions,
        isCompleted: isCompleted ?? this.isCompleted,
      );
}

class MfiLoanProduct {
  final String id;
  final String code;
  final String name;
  final String category;
  final String description;
  final String collateralMode; // portfolio_backed (savings goal) | unsecured
  final double maxLtvPct;
  final double annualInterestRate;
  final double underwritingFeePct;
  final double minAmount;
  final double maxAmount;
  final List<int> termMonthsList;

  const MfiLoanProduct({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.description,
    required this.collateralMode,
    required this.maxLtvPct,
    required this.annualInterestRate,
    required this.underwritingFeePct,
    required this.minAmount,
    required this.maxAmount,
    required this.termMonthsList,
  });
}

class MfiLoan {
  final String id;
  final String productId;
  final String productName;
  final String name;
  final double loanAmount;
  final double totalRepayable;
  final double outstandingBalance;
  final double totalRepaid;
  final double annualInterestRate;
  final int termMonths;
  final double installmentAmount;
  final String status; // active | pending_branch | pending_hq_committee | repaid
  final List<String> collateralGoalIds;
  final DateTime nextDueDate;

  const MfiLoan({
    required this.id,
    required this.productId,
    required this.productName,
    required this.name,
    required this.loanAmount,
    required this.totalRepayable,
    required this.outstandingBalance,
    required this.totalRepaid,
    required this.annualInterestRate,
    required this.termMonths,
    required this.installmentAmount,
    required this.status,
    this.collateralGoalIds = const [],
    required this.nextDueDate,
  });
}

class MfiInsuranceProduct {
  final String id;
  final String code;
  final String name;
  final String category;
  final String insurerName;
  final String description;
  final double annualPremium;
  final double coverageAmount;
  final int installmentsCount;

  const MfiInsuranceProduct({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.insurerName,
    required this.description,
    required this.annualPremium,
    required this.coverageAmount,
    this.installmentsCount = 12,
  });
}

class MfiInsurancePolicy {
  final String id;
  final String policyNumber;
  final String productId;
  final String productName;
  final String category;
  final String insurerName;
  final String status; // active | pending_activation | expired
  final double annualPremium;
  final double paidAmount;
  final double coverageAmount;
  final String beneficiaryName;
  final DateTime endDate;

  const MfiInsurancePolicy({
    required this.id,
    required this.policyNumber,
    required this.productId,
    required this.productName,
    required this.category,
    required this.insurerName,
    required this.status,
    required this.annualPremium,
    required this.paidAmount,
    required this.coverageAmount,
    required this.beneficiaryName,
    required this.endDate,
  });
}

class MfiInsuranceClaim {
  final String id;
  final String policyId;
  final String careType;
  final double amount;
  final String status;
  final String description;
  final DateTime createdAt;

  const MfiInsuranceClaim({
    required this.id,
    required this.policyId,
    required this.careType,
    required this.amount,
    required this.status,
    required this.description,
    required this.createdAt,
  });
}

class MfiEducationCourse {
  final String id;
  final String titleEn;
  final String titleFr;
  final String descriptionEn;
  final String descriptionFr;
  final String category;
  final int durationMinutes;
  final int progressPct;
  final List<String> lessons;

  const MfiEducationCourse({
    required this.id,
    required this.titleEn,
    required this.titleFr,
    required this.descriptionEn,
    required this.descriptionFr,
    required this.category,
    required this.durationMinutes,
    this.progressPct = 0,
    required this.lessons,
  });
}

class MfiNotificationItem {
  final String id;
  final String title;
  final String body;
  final String category;
  final bool isRead;
  final DateTime createdAt;

  const MfiNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    this.category = 'savings',
    this.isRead = false,
    required this.createdAt,
  });

  MfiNotificationItem copyWith({bool? isRead}) => MfiNotificationItem(
        id: id,
        title: title,
        body: body,
        category: category,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );
}

class PortalSnapshotState {
  final bool isAuthenticated;
  final bool isSyncing;
  final ClientProfile profile;
  final ClientWallet wallet;
  final List<WalletTxnItem> walletTransactions;
  final List<MfiBranchItem> branches;
  final List<SavingsProductItem> savingsProducts;
  final List<SavingsGoal> goals;
  final List<MfiLoanProduct> loanProducts;
  final List<MfiLoan> loans;
  final List<MfiInsuranceProduct> insuranceProducts;
  final List<MfiInsurancePolicy> insurancePolicies;
  final List<MfiInsuranceClaim> insuranceClaims;
  final List<MfiEducationCourse> courses;
  final List<MfiNotificationItem> notifications;

  const PortalSnapshotState({
    this.isAuthenticated = false,
    this.isSyncing = false,
    required this.profile,
    required this.wallet,
    this.walletTransactions = const [],
    this.branches = kDefaultBranches,
    this.savingsProducts = kDefaultMfiSavingsProducts,
    this.goals = const [],
    this.loanProducts = const [],
    this.loans = const [],
    this.insuranceProducts = const [],
    this.insurancePolicies = const [],
    this.insuranceClaims = const [],
    this.courses = const [],
    this.notifications = const [],
  });

  int get unreadNotificationCount => notifications.where((n) => !n.isRead).length;

  double get totalGoalSavings =>
      goals.fold<double>(0, (s, g) => s + g.totalBalance);

  double get totalGoalPrincipal =>
      goals.fold<double>(0, (s, g) => s + g.currentPrincipal);

  double get totalGoalInterest =>
      goals.fold<double>(0, (s, g) => s + g.accruedInterest);

  double get totalGoalTarget =>
      goals.fold<double>(0, (s, g) => s + g.targetAmount);

  SavingsGoal? findGoal(String id) {
    for (final g in goals) {
      if (g.id == id) return g;
    }
    return null;
  }

  SavingsProductItem? findSavingsProduct(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final p in savingsProducts) {
      if (p.id == id) return p;
    }
    return null;
  }

  MfiLoanProduct? findLoanProduct(String? id) {
    if (id == null || id.isEmpty) {
      return loanProducts.isNotEmpty ? loanProducts.first : null;
    }
    for (final p in loanProducts) {
      if (p.id == id) return p;
    }
    return loanProducts.isNotEmpty ? loanProducts.first : null;
  }

  MfiLoan? findLoan(String? id) {
    for (final l in loans) {
      if (l.id == id) return l;
    }
    return null;
  }

  MfiInsuranceProduct? findInsuranceProduct(String? id) {
    for (final p in insuranceProducts) {
      if (p.id == id) return p;
    }
    return insuranceProducts.isNotEmpty ? insuranceProducts.first : null;
  }

  MfiInsurancePolicy? findInsurancePolicy(String? id) {
    for (final p in insurancePolicies) {
      if (p.id == id) return p;
    }
    return null;
  }

  PortalSnapshotState copyWith({
    bool? isAuthenticated,
    bool? isSyncing,
    ClientProfile? profile,
    ClientWallet? wallet,
    List<WalletTxnItem>? walletTransactions,
    List<MfiBranchItem>? branches,
    List<SavingsProductItem>? savingsProducts,
    List<SavingsGoal>? goals,
    List<MfiLoanProduct>? loanProducts,
    List<MfiLoan>? loans,
    List<MfiInsuranceProduct>? insuranceProducts,
    List<MfiInsurancePolicy>? insurancePolicies,
    List<MfiInsuranceClaim>? insuranceClaims,
    List<MfiEducationCourse>? courses,
    List<MfiNotificationItem>? notifications,
  }) =>
      PortalSnapshotState(
        isAuthenticated: isAuthenticated ?? this.isAuthenticated,
        isSyncing: isSyncing ?? this.isSyncing,
        profile: profile ?? this.profile,
        wallet: wallet ?? this.wallet,
        walletTransactions: walletTransactions ?? this.walletTransactions,
        branches: branches ?? this.branches,
        savingsProducts: savingsProducts ?? this.savingsProducts,
        goals: goals ?? this.goals,
        loanProducts: loanProducts ?? this.loanProducts,
        loans: loans ?? this.loans,
        insuranceProducts: insuranceProducts ?? this.insuranceProducts,
        insurancePolicies: insurancePolicies ?? this.insurancePolicies,
        insuranceClaims: insuranceClaims ?? this.insuranceClaims,
        courses: courses ?? this.courses,
        notifications: notifications ?? this.notifications,
      );
}

PortalSnapshotState _seedInitialSnapshot({bool isAuthenticated = false}) {
  final now = DateTime.now();
  const branch = MfiBranchItem(
    id: 'branch-dla',
    code: 'DLA-01',
    name: 'Douala Akwa Branch',
    city: 'Douala',
    region: 'Littoral',
    phone: '+237 233 42 10 00',
    address: 'Rue Castelnau, Akwa',
  );

  return PortalSnapshotState(
    isAuthenticated: isAuthenticated,
    profile: const ClientProfile(
      id: 'client-demo-1',
      email: 'client@alphawolfmfi.local',
      fullName: 'Amina Bello',
      phone: '+237 677 11 22 33',
      clientCode: 'MFI-DLA-0001',
      kycStatus: 'VERIFIED',
      homeBranch: branch,
    ),
    wallet: const ClientWallet(
      availableBalance: 350000,
      currency: 'XAF',
      qrPayload: '{"type":"awg_mfi_client","clientCode":"MFI-DLA-0001","branchCode":"DLA-01"}',
    ),
    walletTransactions: [
      WalletTxnItem(
        id: 'wtx-1',
        type: 'deposit',
        channel: 'Daily Collector Cash',
        amount: 150000,
        reference: 'DEP-COL-90211',
        description: 'Cash-in collected by Jean-Baptiste Fotso (AKWA-N)',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      WalletTxnItem(
        id: 'wtx-2',
        type: 'goal_deposit',
        channel: 'Wallet',
        amount: 50000,
        reference: 'GDP-44102',
        description: 'Monthly deposit to School Fees Goal',
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      WalletTxnItem(
        id: 'wtx-3',
        type: 'deposit',
        channel: 'MTN Mobile Money',
        amount: 250000,
        reference: 'MOMO-77129',
        description: 'MTN MoMo wallet top-up',
        createdAt: now.subtract(const Duration(days: 9)),
      ),
    ],
    savingsProducts: kDefaultMfiSavingsProducts,
    goals: [
      SavingsGoal(
        id: 'goal-1',
        title: "Children's School Fees",
        description: 'Back-to-school tuition reserve linked to Contractual Goal Savings.',
        categoryId: 'cat-education',
        categoryName: 'Education',
        categoryIcon: 'graduation-cap',
        savingsProductId: 'sav-goal',
        savingsProductName: 'Contractual Goal Savings',
        savingsProductCode: 'SAV-GOAL',
        savingsTypeName: 'Goal Savings',
        annualInterestRate: 5.5,
        lockInMonths: 3,
        targetAmount: 600000,
        currentPrincipal: 380000,
        accruedInterest: 14200,
        totalDeposits: 380000,
        frozenAsCollateral: 120000,
        recurringAmount: 45000,
        recurringFrequency: 'monthly',
        createdAt: now.subtract(const Duration(days: 160)),
        targetDate: now.add(const Duration(days: 180)),
        maturityDate: now.add(const Duration(days: 60)),
        members: const [
          GoalMemberItem(
            userId: 'client-demo-1',
            fullName: 'Amina Bello',
            role: 'owner',
            contributedAmount: 380000,
            ownershipPct: 100,
          ),
        ],
        transactions: [
          GoalTxnItem(
            id: 'gt-1',
            type: 'interest',
            amount: 5400,
            channel: 'MFI Interest Engine',
            note: 'Quarterly interest capitalized (5.5% p.a.)',
            createdAt: now.subtract(const Duration(days: 3)),
          ),
          GoalTxnItem(
            id: 'gt-2',
            type: 'deposit',
            amount: 50000,
            channel: 'Wallet',
            note: 'Scheduled monthly contribution',
            createdAt: now.subtract(const Duration(days: 12)),
          ),
        ],
      ),
      SavingsGoal(
        id: 'goal-2',
        title: 'Market Shop Expansion',
        description: 'Daily micro-savings collected at Akwa Market North.',
        categoryId: 'cat-business',
        categoryName: 'Business & Trade',
        categoryIcon: 'rocket',
        savingsProductId: 'sav-tontine',
        savingsProductName: 'Daily Micro-Savings (Tontine)',
        savingsProductCode: 'SAV-TONTINE',
        savingsTypeName: 'Daily Micro-Savings',
        annualInterestRate: 4.5,
        lockInMonths: 1,
        targetAmount: 1000000,
        currentPrincipal: 520000,
        accruedInterest: 11850,
        totalDeposits: 520000,
        recurringAmount: 5000,
        recurringFrequency: 'daily',
        createdAt: now.subtract(const Duration(days: 100)),
        targetDate: now.add(const Duration(days: 150)),
        maturityDate: now.subtract(const Duration(days: 10)),
        isGroupGoal: true,
        withdrawalPolicy: 'majority_vote',
        members: const [
          GoalMemberItem(
            userId: 'client-demo-1',
            fullName: 'Amina Bello',
            role: 'owner',
            contributedAmount: 360000,
            ownershipPct: 69,
          ),
          GoalMemberItem(
            userId: 'client-demo-2',
            fullName: 'Sylvie Ngo',
            role: 'member',
            contributedAmount: 160000,
            ownershipPct: 31,
          ),
        ],
      ),
      SavingsGoal(
        id: 'goal-3',
        title: 'Emergency Cash Reserve',
        description: 'Flexible liquid savings accessible anytime at zero penalty.',
        categoryId: 'cat-emergency',
        categoryName: 'Emergency Fund',
        categoryIcon: 'shield-check',
        savingsProductId: 'sav-flex',
        savingsProductName: 'Flexible Everyday Savings',
        savingsProductCode: 'SAV-FLEX',
        savingsTypeName: 'Flexible Savings',
        annualInterestRate: 3.5,
        lockInMonths: 0,
        targetAmount: 500000,
        currentPrincipal: 180000,
        accruedInterest: 3100,
        totalDeposits: 180000,
        recurringAmount: 25000,
        recurringFrequency: 'monthly',
        createdAt: now.subtract(const Duration(days: 150)),
        targetDate: now.add(const Duration(days: 220)),
      ),
    ],
    loanProducts: const [
      MfiLoanProduct(
        id: 'lp-sav-80',
        code: 'LN-SAV-80',
        name: 'Savings Goal-Backed Loan',
        category: 'Portfolio',
        description:
            'Borrow up to 80% of your linked savings goal balance without breaking your term deposit interest.',
        collateralMode: 'portfolio_backed',
        maxLtvPct: 80,
        annualInterestRate: 11.5,
        underwritingFeePct: 1.5,
        minAmount: 25000,
        maxAmount: 10000000,
        termMonthsList: [3, 6, 12, 24],
      ),
      MfiLoanProduct(
        id: 'lp-micro',
        code: 'LN-MICRO',
        name: 'Small Business Micro-Credit',
        category: 'Business',
        description:
            'Working capital financing for merchants and active daily collector savers.',
        collateralMode: 'unsecured',
        maxLtvPct: 0,
        annualInterestRate: 16.0,
        underwritingFeePct: 2.0,
        minAmount: 50000,
        maxAmount: 5000000,
        termMonthsList: [3, 6, 12, 18],
      ),
    ],
    loans: [
      MfiLoan(
        id: 'loan-1',
        productId: 'lp-sav-80',
        productName: 'Savings Goal-Backed Loan',
        name: 'Restock Inventory Advance',
        loanAmount: 120000,
        totalRepayable: 126900,
        outstandingBalance: 84600,
        totalRepaid: 42300,
        annualInterestRate: 11.5,
        termMonths: 6,
        installmentAmount: 21150,
        status: 'active',
        collateralGoalIds: const ['goal-1'],
        nextDueDate: now.add(const Duration(days: 14)),
      ),
    ],
    insuranceProducts: const [
      MfiInsuranceProduct(
        id: 'ins-health',
        code: 'INS-HEALTH',
        name: 'Family Health Shield',
        category: 'Health',
        insurerName: 'NSIA Assurances Cameroun',
        description:
            'Hospitalization, medical consultations, pharmacy, laboratory, and maternity protection.',
        annualPremium: 72000,
        coverageAmount: 2500000,
      ),
      MfiInsuranceProduct(
        id: 'ins-life',
        code: 'INS-LIFE',
        name: 'Credit Life & Savings Protection',
        category: 'Life',
        insurerName: 'AXA Cameroun',
        description:
            'Settles outstanding MFI loans and protects your family savings balance.',
        annualPremium: 36000,
        coverageAmount: 5000000,
      ),
    ],
    insurancePolicies: [
      MfiInsurancePolicy(
        id: 'pol-1',
        policyNumber: 'POL-2026-4410',
        productId: 'ins-health',
        productName: 'Family Health Shield',
        category: 'Health',
        insurerName: 'NSIA Assurances Cameroun',
        status: 'active',
        annualPremium: 72000,
        paidAmount: 42000,
        coverageAmount: 2500000,
        beneficiaryName: 'Ibrahim Bello',
        endDate: now.add(const Duration(days: 190)),
      ),
    ],
    courses: const [
      MfiEducationCourse(
        id: 'edu-1',
        titleEn: 'Building Disciplined Daily Savings',
        titleFr: 'Construire une épargne quotidienne disciplinée',
        descriptionEn: 'Learn how daily micro-savings and compounding grow business capital safely.',
        descriptionFr: 'Apprenez comment la micro-épargne quotidienne fait croître votre capital.',
        category: 'Savings',
        durationMinutes: 12,
        progressPct: 60,
        lessons: ['Why separate goals matter', 'Choosing Flexible vs Term Deposit', 'Working with your daily collector'],
      ),
      MfiEducationCourse(
        id: 'edu-2',
        titleEn: 'Borrowing Smart with Savings-Backed Loans',
        titleFr: 'Emprunter intelligemment avec un prêt garanti par épargne',
        descriptionEn: 'Understand LTV, repayment schedules, and protecting your credit standing.',
        descriptionFr: 'Comprenez le ratio prêt/épargne et la gestion des échéances.',
        category: 'Credit',
        durationMinutes: 15,
        progressPct: 20,
        lessons: ['How LTV works at 80%', 'Branch vs HQ Credit Committee', 'Avoiding late penalties'],
      ),
    ],
    notifications: [
      MfiNotificationItem(
        id: 'n-1',
        title: 'Interest Capitalized',
        body: '5,400 FCFA quarterly interest posted to Children\'s School Fees.',
        category: 'savings',
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
      MfiNotificationItem(
        id: 'n-2',
        title: 'Field Collection Receipt',
        body: 'Jean-Baptiste Fotso collected 150,000 FCFA into your Wallet (DEP-COL-90211).',
        category: 'alerts',
        isRead: false,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ],
  );
}

class PortalSnapshotNotifier extends StateNotifier<PortalSnapshotState> {
  final MfiApiClient _api;

  PortalSnapshotNotifier(this._api) : super(_seedInitialSnapshot());

  Future<void> signIn({required String email, required String password}) async {
    try {
      final res = await _api.login(email: email, password: password);
      final user = Map<String, dynamic>.from(res['user'] as Map? ?? {});
      final branchJson = user['homeBranch'];
      final branch = branchJson is Map
          ? MfiBranchItem.fromJson(Map<String, dynamic>.from(branchJson))
          : state.profile.homeBranch;
      state = state.copyWith(
        isAuthenticated: true,
        profile: ClientProfile(
          id: user['id']?.toString() ?? state.profile.id,
          email: user['email']?.toString() ?? email,
          fullName: user['fullName']?.toString() ?? state.profile.fullName,
          phone: user['phone']?.toString() ?? state.profile.phone,
          clientCode: user['clientCode']?.toString() ?? state.profile.clientCode,
          kycStatus: user['kycStatus']?.toString() ?? 'VERIFIED',
          homeBranch: branch,
        ),
      );
      await syncFromBackend();
    } catch (_) {
      // Seamless local demo session when on-prem server is not running
      state = _seedInitialSnapshot(isAuthenticated: true);
    }
  }

  Future<void> signUp({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required MfiBranchItem homeBranch,
  }) async {
    try {
      await _api.signup(
        fullName: fullName,
        email: email,
        phone: phone,
        password: password,
        homeBranchId: homeBranch.id,
      );
      await syncFromBackend();
    } catch (_) {
      state = state.copyWith(
        isAuthenticated: true,
        profile: ClientProfile(
          id: _uuid.v4(),
          email: email,
          fullName: fullName,
          phone: phone,
          clientCode: 'MFI-${homeBranch.code.split('-').first}-0099',
          kycStatus: 'PENDING',
          homeBranch: homeBranch,
        ),
      );
    }
  }

  Future<void> signOut() async {
    await _api.clearTokens();
    state = _seedInitialSnapshot(isAuthenticated: false);
  }

  Future<void> syncFromBackend() async {
    state = state.copyWith(isSyncing: true);
    try {
      final prodRes = await _api.get('/savings-products');
      if (prodRes.data is List) {
        final list = (prodRes.data as List)
            .whereType<Map>()
            .map((e) => SavingsProductItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (list.isNotEmpty) {
          state = state.copyWith(savingsProducts: list);
        }
      }
    } catch (_) {
      // Keep offline cache / defaults cleanly
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }

  void createGoal({
    required String title,
    required String description,
    required GoalCategoryItem category,
    required SavingsProductItem savingsProduct,
    required double targetAmount,
    required DateTime targetDate,
    required double initialDeposit,
    required double recurringAmount,
    required String recurringFrequency,
    required bool isGroupGoal,
    required String withdrawalPolicy,
    required int voteApprovalThreshold,
  }) {
    final now = DateTime.now();
    final maturity = savingsProduct.lockInMonths > 0
        ? DateTime(now.year, now.month + savingsProduct.lockInMonths, now.day)
        : null;

    final goal = SavingsGoal(
      id: 'goal-${_uuid.v4().substring(0, 8)}',
      title: title,
      description: description,
      categoryId: category.id,
      categoryName: category.name,
      categoryIcon: category.icon,
      savingsProductId: savingsProduct.id,
      savingsProductName: savingsProduct.name,
      savingsProductCode: savingsProduct.code,
      savingsTypeName: savingsProduct.typeName,
      annualInterestRate: savingsProduct.annualInterestRate,
      lockInMonths: savingsProduct.lockInMonths,
      targetAmount: targetAmount,
      currentPrincipal: initialDeposit,
      totalDeposits: initialDeposit,
      recurringAmount: recurringAmount,
      recurringFrequency: recurringFrequency,
      createdAt: now,
      targetDate: targetDate,
      maturityDate: maturity,
      isGroupGoal: isGroupGoal,
      withdrawalPolicy: withdrawalPolicy,
      voteApprovalThreshold: voteApprovalThreshold,
      members: [
        GoalMemberItem(
          userId: state.profile.id,
          fullName: state.profile.fullName,
          role: 'owner',
          contributedAmount: initialDeposit,
          ownershipPct: 100,
        ),
      ],
      transactions: initialDeposit > 0
          ? [
              GoalTxnItem(
                id: 'gt-${_uuid.v4().substring(0, 6)}',
                type: 'deposit',
                amount: initialDeposit,
                channel: 'Wallet',
                note: 'Initial goal deposit',
                createdAt: now,
              ),
            ]
          : const [],
    );

    final nextWalletBal =
        math.max(0.0, state.wallet.availableBalance - initialDeposit);
    final nextTxns = [
      if (initialDeposit > 0)
        WalletTxnItem(
          id: 'wtx-${_uuid.v4().substring(0, 6)}',
          type: 'goal_deposit',
          channel: 'Wallet',
          amount: initialDeposit,
          reference: 'GDP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
          description: 'Initial deposit to $title',
          createdAt: now,
        ),
      ...state.walletTransactions,
    ];

    state = state.copyWith(
      wallet: state.wallet.copyWith(availableBalance: nextWalletBal),
      walletTransactions: nextTxns,
      goals: [goal, ...state.goals],
    );
  }

  String? depositToGoal(String goalId, double amount, {String note = ''}) {
    if (amount <= 0) return 'Enter a valid amount.';
    if (amount > state.wallet.availableBalance) {
      return 'Insufficient wallet balance.';
    }
    final now = DateTime.now();
    final updatedGoals = state.goals.map((g) {
      if (g.id != goalId) return g;
      return g.copyWith(
        currentPrincipal: g.currentPrincipal + amount,
        totalDeposits: g.totalDeposits + amount,
        transactions: [
          GoalTxnItem(
            id: 'gt-${_uuid.v4().substring(0, 6)}',
            type: 'deposit',
            amount: amount,
            channel: 'Wallet',
            note: note.isEmpty ? 'Savings deposit' : note,
            createdAt: now,
          ),
          ...g.transactions,
        ],
      );
    }).toList();

    final g = state.findGoal(goalId);
    state = state.copyWith(
      wallet: state.wallet.copyWith(
        availableBalance: state.wallet.availableBalance - amount,
      ),
      walletTransactions: [
        WalletTxnItem(
          id: 'wtx-${_uuid.v4().substring(0, 6)}',
          type: 'goal_deposit',
          channel: 'Wallet',
          amount: amount,
          reference: 'GDP-${now.millisecondsSinceEpoch.toString().substring(7)}',
          description: 'Deposit to ${g?.title ?? "Goal"}',
          createdAt: now,
        ),
        ...state.walletTransactions,
      ],
      goals: updatedGoals,
    );
    return null;
  }

  String? withdrawFromGoal(String goalId, double amount) {
    final g = state.findGoal(goalId);
    if (g == null) return 'Goal not found.';
    if (amount <= 0) return 'Enter a valid amount.';
    if (amount > g.availableToWithdraw) {
      return 'Exceeds unlocked available balance (frozen as loan collateral).';
    }
    final product = state.findSavingsProduct(g.savingsProductId) ??
        kDefaultMfiSavingsProducts.first;
    final preview = SavingsCompoundingEngine.previewWithdrawal(
      requestedAmount: amount,
      product: product,
      maturityDate: g.maturityDate,
    );
    if (!preview.allowed) {
      return 'Early withdrawal is locked until maturity for this product.';
    }

    final now = DateTime.now();
    final updatedGoals = state.goals.map((item) {
      if (item.id != goalId) return item;
      return item.copyWith(
        currentPrincipal: math.max(0, item.currentPrincipal - amount),
        totalWithdrawals: item.totalWithdrawals + amount,
        transactions: [
          GoalTxnItem(
            id: 'gt-${_uuid.v4().substring(0, 6)}',
            type: 'withdrawal',
            amount: amount,
            penaltyAmount: preview.penaltyAmount,
            channel: 'Wallet',
            note: preview.isWithinLockIn
                ? 'Early withdrawal (${preview.penaltyPct}% fee)'
                : 'Withdrawal to wallet',
            createdAt: now,
          ),
          ...item.transactions,
        ],
      );
    }).toList();

    state = state.copyWith(
      wallet: state.wallet.copyWith(
        availableBalance: state.wallet.availableBalance + preview.netPayout,
      ),
      walletTransactions: [
        WalletTxnItem(
          id: 'wtx-${_uuid.v4().substring(0, 6)}',
          type: 'goal_withdrawal',
          channel: 'Wallet',
          amount: preview.netPayout,
          feeAmount: preview.penaltyAmount,
          reference: 'GWD-${now.millisecondsSinceEpoch.toString().substring(7)}',
          description: 'Withdrawal from ${g.title}',
          createdAt: now,
        ),
        ...state.walletTransactions,
      ],
      goals: updatedGoals,
    );
    return null;
  }

  void walletDeposit(double amount, String channel) {
    final now = DateTime.now();
    state = state.copyWith(
      wallet: state.wallet.copyWith(
        availableBalance: state.wallet.availableBalance + amount,
      ),
      walletTransactions: [
        WalletTxnItem(
          id: 'wtx-${_uuid.v4().substring(0, 6)}',
          type: 'deposit',
          channel: channel,
          amount: amount,
          reference: 'DEP-${now.millisecondsSinceEpoch.toString().substring(7)}',
          description: 'Wallet cash-in via $channel',
          createdAt: now,
        ),
        ...state.walletTransactions,
      ],
    );
  }

  String? walletWithdraw(double amount, String channel) {
    if (amount > state.wallet.availableBalance) {
      return 'Insufficient wallet balance.';
    }
    final now = DateTime.now();
    state = state.copyWith(
      wallet: state.wallet.copyWith(
        availableBalance: state.wallet.availableBalance - amount,
      ),
      walletTransactions: [
        WalletTxnItem(
          id: 'wtx-${_uuid.v4().substring(0, 6)}',
          type: 'withdrawal',
          channel: channel,
          amount: amount,
          reference: 'WDR-${now.millisecondsSinceEpoch.toString().substring(7)}',
          description: 'Wallet cash-out via $channel',
          createdAt: now,
        ),
        ...state.walletTransactions,
      ],
    );
    return null;
  }

  void applyForLoan({
    required MfiLoanProduct product,
    required String name,
    required double amount,
    required int termMonths,
    required List<String> collateralGoalIds,
  }) {
    final total = amount * (1 + (product.annualInterestRate / 100) * (termMonths / 12));
    // Matches backend branch authority rule: <= 2,000,000 XAF stays at branch; above goes to HQ
    final status = amount <= 2000000 ? 'pending_branch' : 'pending_hq_committee';
    final loan = MfiLoan(
      id: 'loan-${_uuid.v4().substring(0, 6)}',
      productId: product.id,
      productName: product.name,
      name: name,
      loanAmount: amount,
      totalRepayable: total,
      outstandingBalance: total,
      totalRepaid: 0,
      annualInterestRate: product.annualInterestRate,
      termMonths: termMonths,
      installmentAmount: total / math.max(1, termMonths),
      status: status,
      collateralGoalIds: collateralGoalIds,
      nextDueDate: DateTime.now().add(const Duration(days: 30)),
    );
    state = state.copyWith(loans: [loan, ...state.loans]);
  }

  String? repayLoan(String loanId, double amount) {
    if (amount > state.wallet.availableBalance) return 'Insufficient wallet balance.';
    final now = DateTime.now();
    final updated = state.loans.map((l) {
      if (l.id != loanId) return l;
      final paid = math.min(amount, l.outstandingBalance);
      final remaining = math.max(0.0, l.outstandingBalance - paid);
      return MfiLoan(
        id: l.id,
        productId: l.productId,
        productName: l.productName,
        name: l.name,
        loanAmount: l.loanAmount,
        totalRepayable: l.totalRepayable,
        outstandingBalance: remaining,
        totalRepaid: l.totalRepaid + paid,
        annualInterestRate: l.annualInterestRate,
        termMonths: l.termMonths,
        installmentAmount: l.installmentAmount,
        status: remaining <= 1 ? 'repaid' : 'active',
        collateralGoalIds: l.collateralGoalIds,
        nextDueDate: l.nextDueDate.add(const Duration(days: 30)),
      );
    }).toList();
    state = state.copyWith(
      wallet: state.wallet.copyWith(availableBalance: state.wallet.availableBalance - amount),
      walletTransactions: [
        WalletTxnItem(
          id: 'wtx-${_uuid.v4().substring(0, 6)}',
          type: 'loan_repayment',
          channel: 'Wallet',
          amount: amount,
          reference: 'LRP-${now.millisecondsSinceEpoch.toString().substring(7)}',
          description: 'Loan repayment',
          createdAt: now,
        ),
        ...state.walletTransactions,
      ],
      loans: updated,
    );
    return null;
  }

  void subscribeInsurance({
    required MfiInsuranceProduct product,
    required String beneficiaryName,
  }) {
    final now = DateTime.now();
    final pol = MfiInsurancePolicy(
      id: 'pol-${_uuid.v4().substring(0, 6)}',
      policyNumber: 'POL-${now.year}-${now.millisecondsSinceEpoch.toString().substring(9)}',
      productId: product.id,
      productName: product.name,
      category: product.category,
      insurerName: product.insurerName,
      status: 'active',
      annualPremium: product.annualPremium,
      paidAmount: product.annualPremium / 12,
      coverageAmount: product.coverageAmount,
      beneficiaryName: beneficiaryName,
      endDate: DateTime(now.year + 1, now.month, now.day),
    );
    state = state.copyWith(insurancePolicies: [pol, ...state.insurancePolicies]);
  }

  void submitClaim({
    required String policyId,
    required String careType,
    required double amount,
    required String description,
  }) {
    final claim = MfiInsuranceClaim(
      id: 'clm-${_uuid.v4().substring(0, 6)}',
      policyId: policyId,
      careType: careType,
      amount: amount,
      status: 'submitted',
      description: description,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(insuranceClaims: [claim, ...state.insuranceClaims]);
  }

  void markAllNotificationsRead() {
    state = state.copyWith(
      notifications: state.notifications.map((n) => n.copyWith(isRead: true)).toList(),
    );
  }
}

final portalSnapshotProvider =
    StateNotifierProvider<PortalSnapshotNotifier, PortalSnapshotState>((ref) {
  return PortalSnapshotNotifier(ref.watch(mfiApiClientProvider));
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  return ref.watch(portalSnapshotProvider).unreadNotificationCount;
});
