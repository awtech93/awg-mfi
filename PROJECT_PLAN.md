# AWG-MFI Multi-Branch On-Premise Platform — Master Plan

**Workspace:** `c:\Users\smart home\AWG-MFI`  
**Reference App:** `C:\Users\smart home\.gemini\antigravity\scratch\alpha-wolf\flutter_client_portal`  
**Default White-Label Preset:** **Alpha Wolf MFI** (`XAF`, petrol-teal `#0A4D64`)  
**Status:** Active Implementation  

---

## 1. Strategic Architecture & Non-Negotiable Principles

1. **Zero Supabase / 100% Self-Hosted On-Premise Backend**:
   - No `supabase_flutter`, no Supabase URLs/keys, no mandatory external cloud SaaS.
   - Runs locally on MFI-owned servers or private VPC via **Docker Compose** (`NestJS API + PostgreSQL 16 + Redis 7/BullMQ + MinIO S3 + Admin Portal + Caddy TLS`).
   - Built for central bank / **COBAC / EMF local data residency compliance**.
2. **Zero Investment Products & Zero Multi-Currency Wallets**:
   - Locked to a **single operating currency per MFI build** (e.g., `XAF`).
   - Removes FX rate tables, `exchange_rates`, `Convert` button/sheet, multi-currency wallet carousel, Preferred Currency settings, Mutual Funds, Buy/Sell NAV, shares, and dividends.
3. **Markets → Savings Products**:
   - The AWG **Markets** feature is replaced by **Savings Products** (`/app/savings-products` & `/app/savings-products/:productId`).
   - Savings Products represent the MFI's deposit/savings assets (e.g., *Flexible Everyday Savings*, *Term Deposit / DAT*, *Contractual Goal Savings*, *Daily Micro-Savings / Tontine*) that link directly to user goals.
4. **Corrected Goal Creation Flow**:
   - Users **start by tapping `+ Create Goal`** on the Goals Dashboard (`/app` → `/app/goals/create`).
   - **Step 1 — Goal Details & Schedule**: Category, Goal Title, Target Amount (single MFI currency), Target Date, Recurring Contribution & Frequency (`Daily` / `Weekly` / `Biweekly` / `Monthly`), Optional Initial Deposit, Optional Group Goal & Governance (invitations, `creator_only` / `majority_vote` / `unanimous`, vote threshold).
   - **Step 2 — Select Linked Savings Product**: Inside the goal creation flow, the user picks the MFI Savings Product to link to their goal. Cards display annual interest rate (`% p.a.`), compounding cadence, lock-in period, minimum deposit, early withdrawal penalty, and compatibility badges against Step 1 inputs. Selecting a product renders a live deterministic **`SavingsCompoundingEngine`** projection (Principal Saved, Projected Interest Earned, Projected Maturity Value).
   - **Step 3 — Review Terms & Confirm → Done**: Consolidated review + early withdrawal consent checkbox → creates goal linked to `savingsProductId` → Done screen with 1-click **Deposit Now**.
5. **Preserved AWG Capabilities**:
   - **Loans** (Savings Goal-Backed LTV with `GoalFreeze` collateral locks + Unsecured credit, installment calculator, repayment schedule).
   - **Insurance** (Active/Inactive policies, Health & Life enrollment, installment payments, claims lifecycle).
   - **Savings Report** (replaces Wealth Report — `By Goal | By Savings Type | By Product`, `My Share` vs. `Full Group Pool`).
   - **Tim AI Advisor V4.0** (contextual Orb drawer + full screen, pluggable Gemini / local Ollama / deterministic MFI savings & loan coaching).
   - **Education**, **Subscription**, **Referral**, **Notifications**, **Profile & KYC**, **Settings**, **Light/Dark Aurora Glass UI**, **EN/FR Bilingual**, **Biometric Unlock**, **Offline Hive Cache**.

---

## 2. Multi-Branch Hierarchy (HQ vs. Branch Isolation)

Every data table, double-entry ledger account, API guard, report, and portal screen enforces **strict HQ vs. Branch isolation** server-side (never UI-only):

| Capability | Branch Admin / Branch Staff (Locked to Own Branch) | MFI Headquarters (All Branches + Drill-Down) |
| :--- | :--- | :--- |
| **JWT & Server Guard** | `scope: 'BRANCH'`, `branchIds: ['branch-dla']`; cross-branch ID requests return **`403 Forbidden`** + audit log | `scope: 'HQ'`, `branchIds: ['*']`; views Consolidated or drills into any single branch |
| **Admin Portal Header** | Locked pill: `Branch: Douala Akwa (DLA-01)` | Interactive **Branch Switcher**: `All Branches (Consolidated)` or individual branch |
| **Dashboard & KPIs** | Own branch savings mobilized, inflows/outflows, PAR 1/30/90, vault & collector cash | Consolidated totals + **Branch Comparison Leaderboard** |
| **Branch & Vault Management** | Read-only own branch info | Create/edit branches, set vault limits & loan ceilings, **HQ ↔ Branch Vault Transfers**, Inter-Branch Clearing |
| **Savings / Loan / Insurance Catalog** | Read-only active products enabled for their branch | **Product Studio**: Create/edit/toggle products & per-branch availability |
| **Clients, KYC & Teller POS** | Own branch clients only; KYC review & counter Cash-In/Out against **Branch Vault** | All clients, approve **Home-Branch Transfers**, cross-branch audit |
| **Daily Collectors & EOD** | Own branch collectors & zones; verify physical EOD cash into **Branch Vault**, record shortages/overages | Nationwide collector supervision, cross-branch EOD compliance & variance escalation |
| **Loans & Credit Committee** | Approve loans **≤ branch `loanApprovalLimit`**; manage branch repayments | **HQ Credit Committee Queue** for loans exceeding branch ceiling; MFI-wide PAR |
| **Treasury & Ledger** | Branch vault journal & teller blotters | Consolidated Trial Balance, Inter-Branch Clearing reconciliation, COBAC exports |

### Inter-Branch Clearing Ledger Rule
- Every cash transaction records both `homeBranchId` (client's owning branch) and `originatingBranchId` (processing branch/teller).
- When `homeBranchId !== originatingBranchId`, `LedgerService.postBalancedEntry()` automatically routes the offsetting leg through **`INTER_BRANCH_CLEARING`** so both branch vaults and client custody sub-ledgers stay strictly balanced (`SUM(debits) === SUM(credits)`).

---

## 3. Monorepo & Component Blueprint

```text
AWG-MFI/
├── PROJECT_PLAN.md           # This master plan & live implementation checklist
├── README.md                 # Monorepo setup & run guide
├── backend/                  # Self-hosted NestJS + Prisma + PostgreSQL 16 API
│   ├── prisma/schema.prisma  # Multi-branch, ledger, savings, goals, loans, insurance, collectors
│   ├── prisma/seed.ts        # Alpha Wolf MFI HQ + Douala + Yaoundé seed data
│   └── src/
│       ├── common/guards/    # JwtAuthGuard, BranchScopeGuard, PermissionsGuard
│       ├── common/math/      # Savings compounding & early-withdrawal penalty math
│       └── modules/          # auth, ledger, branches, savings-products, goals, wallet,
│                             # loans, insurance, collectors, reports, education,
│                             # notifications, account, advisor, workers
├── apps/
│   ├── client_app/           # Flutter Native App (iOS & Android) — MFI Clients
│   ├── admin_portal/         # React + TS + Vite Web Portal — HQ & Branch Admin
│   └── collector_app/        # Flutter Native App (iOS & Android) — MFI Daily Collectors
└── deploy/                   # On-premise Docker Compose, Caddyfile, backup scripts
```

### Core Account Types (Double-Entry Ledger)
- `BRANCH_VAULT` — Physical cash vault per branch (and HQ master vault)
- `OPERATIONS_FLOAT` — Teller / POS / digital gateway operating float
- `CLIENT_CUSTODY` — Client wallet & goal savings liabilities (strictly segregated from MFI revenue)
- `COLLECTOR_CASH` — Cash-in-hand sub-ledger per daily collector
- `INTER_BRANCH_CLEARING` — Automatic cross-branch settlement clearing
- `LOAN_PORTFOLIO` — Outstanding loan principal receivable
- `INTEREST_EXPENSE` — Savings interest accrued/capitalized expense
- `MFI_REVENUE` — Loan interest, fees, early-withdrawal penalties

---

## 4. Implementation & Verification Checklist

- [x] **Phase 1 — Monorepo & Plan**: Initialize git, `.gitignore`, `README.md`, `PROJECT_PLAN.md`, and directory skeleton.
- [x] **Phase 2 — Self-Hosted Multi-Branch Backend & Deployment Pack**:
  - [x] Comprehensive `prisma/schema.prisma` & `prisma/seed.ts` (HQ + 2 branches, 4 savings products, loan/insurance products, collectors, clients).
  - [x] NestJS modules (`auth`, `ledger`, `branches`, `savings-products`, `goals`, `wallet`, `loans`, `insurance`, `collectors`, `reports`, `platform`).
  - [x] Swagger/OpenAPI docs at `/api/docs`.
  - [x] On-premise deployment pack (`deploy/docker-compose.yml`, `Dockerfile`s, `Caddyfile`, `.env.example`, backup scripts).
  - [x] Verified: `prisma generate` (v5.22.0), `nest build` (0 errors), `jest` (**11/11 passed**).
- [x] **Phase 3 — MFI Client Native App (`apps/client_app`)**:
  - [x] Port `alpha-wolf/flutter_client_portal` UI, design tokens, aurora glass theme, EN/FR engine, Hive cache, biometrics.
  - [x] Removed all `supabase_flutter`, investment products, NAV, dividends, and multi-currency FX code.
  - [x] Wired `MfiApiClient` (`Dio` + JWT in `flutter_secure_storage` + offline fallback).
  - [x] Built `SavingsProductsScreen` & `SavingsProductDetailsScreen` (replacing Markets).
  - [x] Built corrected 3-step `CreateGoalScreen` (Details → Select Linked Savings Product → Confirm).
  - [x] Updated Goal details/breakdown/plan, Single-Currency Wallet + Client QR Code, Savings Report, Loans (Savings-Backed), Insurance, Tim AI V4.0, Education, Auth (with Home Branch picker), Settings (no currency switcher).
  - [x] Verified: `flutter analyze --no-fatal-infos` (0 errors) & `flutter test` (**5/5 passed**).
- [x] **Phase 4 — Multi-Branch MFI Admin & Operations Portal (`apps/admin_portal`)**:
  - [x] React + TypeScript + Vite + Tailwind + Recharts + Lucide Icons.
  - [x] HQ vs. Branch scope switching (demo role switcher for immediate evaluation: HQ Admin / Douala Branch Manager / Yaoundé Branch Manager).
  - [x] Pages: Login, Dashboard (+ HQ Branch Leaderboard), Branches & Vault Transfers, Savings Products Studio, Clients & Branch POS, Collectors & EOD Reconciliation Desk, Loans (+ HQ Credit Committee), Insurance & Claims, Treasury & Double-Entry Ledger, Staff/Settings.
  - [x] Verified: `tsc --noEmit && vite build` (**0 errors**, built cleanly to `dist/`).
- [x] **Phase 5 — MFI Daily Collector Native App (`apps/collector_app`)**:
  - [x] Flutter offline-first app locked to collector's assigned branch & zone.
  - [x] Offline sync queue with UUID idempotency keys & deduplication.
  - [x] ESC/POS 58mm/80mm thermal receipt builder, float cap enforcement, XAF denomination EOD handover.
  - [x] Verified: `flutter analyze --no-fatal-infos` (**No issues found**) & `flutter test` (**4/4 passed**).
- [x] **Phase 6 — Final Cross-Platform Verification**:
  - [x] All 4 build & test suites passed cleanly (`backend`, `apps/client_app`, `apps/admin_portal`, `apps/collector_app`).
  - [x] `PROJECT_PLAN.md` updated with final verified status.
