import React, { useMemo, useState } from 'react';
import {
  Building2,
  LayoutDashboard,
  PiggyBank,
  Users,
  WalletCards,
  Banknote,
  ShieldCheck,
  BookOpen,
  Settings,
  LogOut,
  CheckCircle2,
  AlertTriangle,
  Lock,
  ArrowRightLeft,
} from 'lucide-react';
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
} from 'recharts';
import {
  DEMO_USERS,
  INITIAL_BRANCHES,
  INITIAL_CLIENTS,
  INITIAL_COLLECTORS,
  INITIAL_INSURANCE,
  INITIAL_LEDGER,
  INITIAL_LOANS,
  INITIAL_SAVINGS_PRODUCTS,
  type BranchRecord,
  type ClientRecord,
  type CollectorRecord,
  type LoanRecord,
  type SavingsProductRecord,
  type StaffSession,
  fmtXaf,
} from './data/mfiStore';

type NavKey =
  | 'dashboard'
  | 'branches'
  | 'savings'
  | 'clients'
  | 'collectors'
  | 'loans'
  | 'insurance'
  | 'ledger'
  | 'settings';

export default function App() {
  const [session, setSession] = useState<StaffSession | null>(null);
  const [activeNav, setActiveNav] = useState<NavKey>('dashboard');
  const [hqBranchFilter, setHqBranchFilter] = useState<string>('ALL');

  const [branches, setBranches] = useState<BranchRecord[]>(INITIAL_BRANCHES);
  const [products, setProducts] = useState<SavingsProductRecord[]>(INITIAL_SAVINGS_PRODUCTS);
  const [clients, setClients] = useState<ClientRecord[]>(INITIAL_CLIENTS);
  const [collectors, setCollectors] = useState<CollectorRecord[]>(INITIAL_COLLECTORS);
  const [loans, setLoans] = useState<LoanRecord[]>(INITIAL_LOANS);
  const [toast, setToast] = useState<string | null>(null);

  const notify = (msg: string) => {
    setToast(msg);
    setTimeout(() => setToast(null), 3200);
  };

  // Effective branch filter enforced by staff scope
  const activeBranchId = useMemo(() => {
    if (!session) return null;
    if (session.scope === 'BRANCH') return session.branchId;
    return hqBranchFilter === 'ALL' ? null : hqBranchFilter;
  }, [session, hqBranchFilter]);

  const scopedBranches = useMemo(
    () => (activeBranchId ? branches.filter((b) => b.id === activeBranchId) : branches),
    [branches, activeBranchId],
  );
  const scopedClients = useMemo(
    () => (activeBranchId ? clients.filter((c) => c.branchId === activeBranchId) : clients),
    [clients, activeBranchId],
  );
  const scopedCollectors = useMemo(
    () => (activeBranchId ? collectors.filter((c) => c.branchId === activeBranchId) : collectors),
    [collectors, activeBranchId],
  );
  const scopedLoans = useMemo(
    () => (activeBranchId ? loans.filter((l) => l.branchId === activeBranchId) : loans),
    [loans, activeBranchId],
  );
  const scopedInsurance = useMemo(
    () => (activeBranchId ? INITIAL_INSURANCE.filter((i) => i.branchId === activeBranchId) : INITIAL_INSURANCE),
    [activeBranchId],
  );

  const branchName = (id: string | null) =>
    id ? branches.find((b) => b.id === id)?.code ?? id : 'HQ / Global';

  if (!session) {
    return (
      <div className="min-h-screen bg-gradient-to-br from-slate-900 via-petrol-dark to-petrol flex items-center justify-center p-6">
        <div className="w-full max-w-lg bg-white rounded-3xl shadow-2xl p-8 space-y-6">
          <div className="text-center space-y-2">
            <div className="mx-auto w-14 h-14 rounded-2xl bg-petrol text-white flex items-center justify-center font-black text-xl">
              AW
            </div>
            <h1 className="text-2xl font-bold text-slate-900">Alpha Wolf MFI Admin Portal</h1>
            <p className="text-sm text-slate-500">
              Self-Hosted Multi-Branch Console · Choose an account to evaluate HQ vs. Branch isolation
            </p>
          </div>
          <div className="space-y-3">
            {DEMO_USERS.map((u) => (
              <button
                key={u.userId}
                onClick={() => {
                  setSession(u);
                  setHqBranchFilter('ALL');
                  setActiveNav('dashboard');
                }}
                className="w-full flex items-center justify-between p-4 rounded-2xl border border-slate-200 hover:border-petrol hover:bg-sky-50/50 transition text-left"
              >
                <div>
                  <div className="font-semibold text-slate-900">{u.fullName}</div>
                  <div className="text-xs text-slate-500">{u.email} · {u.roleLabel}</div>
                </div>
                <span
                  className={`px-3 py-1 rounded-full text-xs font-bold ${
                    u.scope === 'HQ'
                      ? 'bg-emerald-100 text-emerald-800'
                      : 'bg-sky-100 text-sky-800'
                  }`}
                >
                  {u.scope === 'HQ' ? 'ALL BRANCHES' : u.branchCode}
                </span>
              </button>
            ))}
          </div>
          <p className="text-[11px] text-center text-slate-400">
            Zero Supabase · Local PostgreSQL 16 + Double-Entry Ledger · Single Currency (XAF)
          </p>
        </div>
      </div>
    );
  }

  const isHq = session.scope === 'HQ';

  const navItems: Array<{ key: NavKey; label: string; icon: React.ReactNode; hqOnly?: boolean }> = [
    { key: 'dashboard', label: 'Dashboard', icon: <LayoutDashboard size={18} /> },
    { key: 'branches', label: 'Branches & Vaults', icon: <Building2 size={18} />, hqOnly: true },
    { key: 'savings', label: 'Savings Products', icon: <PiggyBank size={18} /> },
    { key: 'clients', label: 'Clients & Branch POS', icon: <Users size={18} /> },
    { key: 'collectors', label: 'Collectors & EOD', icon: <WalletCards size={18} /> },
    { key: 'loans', label: 'Loans & Credit', icon: <Banknote size={18} /> },
    { key: 'insurance', label: 'Insurance & Claims', icon: <ShieldCheck size={18} /> },
    { key: 'ledger', label: 'Treasury & Ledger', icon: <BookOpen size={18} /> },
    { key: 'settings', label: 'Staff & Settings', icon: <Settings size={18} /> },
  ];

  const totalSavings = scopedBranches.reduce((s, b) => s + b.savingsMobilized, 0);
  const totalLoans = scopedBranches.reduce((s, b) => s + b.loanPortfolio, 0);
  const totalVault = scopedBranches.reduce((s, b) => s + b.vaultBalance, 0);
  const totalCollectorCash = scopedCollectors.reduce((s, c) => s + c.cashInHand, 0);
  const avgPar =
    scopedBranches.length > 0
      ? (scopedBranches.reduce((s, b) => s + b.par30Pct, 0) / scopedBranches.length).toFixed(2)
      : '0.00';

  return (
    <div className="min-h-screen flex bg-slate-50 text-slate-900">
      {/* Sidebar */}
      <aside className="w-64 bg-petrol-dark text-white flex flex-col shrink-0">
        <div className="p-5 border-b border-white/10">
          <div className="font-black text-lg tracking-tight">Alpha Wolf MFI</div>
          <div className="text-xs text-sky-200 mt-0.5">
            {isHq ? 'HQ Executive Console' : `${session.branchCode} Branch Portal`}
          </div>
        </div>
        <nav className="flex-1 p-3 space-y-1">
          {navItems
            .filter((n) => !n.hqOnly || isHq)
            .map((item) => (
              <button
                key={item.key}
                onClick={() => setActiveNav(item.key)}
                className={`w-full flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
                  activeNav === item.key
                    ? 'bg-white text-petrol-dark shadow'
                    : 'text-sky-100 hover:bg-white/10'
                }`}
              >
                {item.icon}
                {item.label}
              </button>
            ))}
        </nav>
        <div className="p-4 border-t border-white/10 space-y-2">
          <div className="text-xs">
            <div className="font-semibold">{session.fullName}</div>
            <div className="text-sky-200">{session.roleLabel}</div>
          </div>
          <button
            onClick={() => setSession(null)}
            className="w-full flex items-center justify-center gap-2 px-3 py-2 rounded-lg bg-rose-600 hover:bg-rose-500 text-xs font-semibold"
          >
            <LogOut size={14} /> Switch Role / Sign Out
          </button>
        </div>
      </aside>

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-w-0">
        {/* Top Scope Header */}
        <header className="h-16 bg-white border-b border-slate-200 px-6 flex items-center justify-between">
          <div>
            <h2 className="font-bold text-slate-900 capitalize">
              {navItems.find((n) => n.key === activeNav)?.label}
            </h2>
            <p className="text-xs text-slate-500">
              Operating Currency: XAF · {isHq ? 'Multi-Branch HQ Visibility' : 'Strict Branch Isolation Active'}
            </p>
          </div>
          <div className="flex items-center gap-3">
            {isHq ? (
              <select
                value={hqBranchFilter}
                onChange={(e) => setHqBranchFilter(e.target.value)}
                className="px-3 py-2 rounded-xl border border-slate-300 text-sm font-medium bg-white"
              >
                <option value="ALL">All Branches (Consolidated)</option>
                {branches.map((b) => (
                  <option key={b.id} value={b.id}>
                    {b.name} ({b.code})
                  </option>
                ))}
              </select>
            ) : (
              <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-sky-100 text-petrol text-xs font-bold">
                <Lock size={13} /> Locked to Branch: {session.branchCode}
              </span>
            )}
          </div>
        </header>

        {toast && (
          <div className="mx-6 mt-4 px-4 py-2.5 rounded-xl bg-emerald-600 text-white text-sm font-medium shadow">
            {toast}
          </div>
        )}

        <main className="p-6 space-y-6 overflow-y-auto">
          {/* ---------------- DASHBOARD ---------------- */}
          {activeNav === 'dashboard' && (
            <>
              <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
                <KpiCard label="Savings Mobilized" value={fmtXaf(totalSavings)} sub={`${scopedClients.length} shown clients`} color="bg-petrol" />
                <KpiCard label="Loan Portfolio" value={fmtXaf(totalLoans)} sub={`PAR 30: ${avgPar}%`} color="bg-emerald-700" />
                <KpiCard label="Branch Vault Cash" value={fmtXaf(totalVault)} sub={isHq && !activeBranchId ? 'All vaults combined' : 'Assigned branch vault'} color="bg-sky-700" />
                <KpiCard label="Collector Cash-in-Hand" value={fmtXaf(totalCollectorCash)} sub={`${scopedCollectors.length} active collectors`} color="bg-amber-600" />
              </div>

              <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                <div className="bg-white rounded-2xl border border-slate-200 p-5">
                  <h3 className="font-bold mb-4">Savings vs. Loan Portfolio by Branch</h3>
                  <div className="h-64">
                    <ResponsiveContainer width="100%" height="100%">
                      <BarChart data={scopedBranches.map((b) => ({ name: b.code, Savings: b.savingsMobilized / 1e6, Loans: b.loanPortfolio / 1e6 }))}>
                        <CartesianGrid strokeDasharray="3 3" stroke="#e2e8f0" />
                        <XAxis dataKey="name" />
                        <YAxis unit="M" />
                        <Tooltip />
                        <Bar dataKey="Savings" fill="#0A4D64" radius={[6, 6, 0, 0]} />
                        <Bar dataKey="Loans" fill="#10B981" radius={[6, 6, 0, 0]} />
                      </BarChart>
                    </ResponsiveContainer>
                  </div>
                </div>

                <div className="bg-white rounded-2xl border border-slate-200 p-5">
                  <h3 className="font-bold mb-4">
                    {isHq ? 'HQ Branch Comparison Leaderboard' : 'My Branch Summary'}
                  </h3>
                  <div className="space-y-3">
                    {scopedBranches.map((b) => (
                      <div key={b.id} className="p-3.5 rounded-xl border border-slate-200 flex items-center justify-between">
                        <div>
                          <div className="font-semibold text-sm">{b.name} ({b.code})</div>
                          <div className="text-xs text-slate-500">
                            {b.activeClients} clients · PAR 30: {b.par30Pct}% · Loan ceiling: {fmtXaf(b.loanApprovalLimit)}
                          </div>
                        </div>
                        <div className="text-right">
                          <div className="font-bold text-sm text-petrol">{fmtXaf(b.savingsMobilized)}</div>
                          <div className="text-[11px] text-emerald-700">Vault: {fmtXaf(b.vaultBalance)}</div>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            </>
          )}

          {/* ---------------- BRANCHES (HQ ONLY) ---------------- */}
          {activeNav === 'branches' && isHq && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <div className="flex items-center justify-between">
                <h3 className="font-bold text-lg">Branch Directory & HQ Vault Transfers</h3>
                <button
                  onClick={() => {
                    const code = `BFC-0${branches.length + 1}`;
                    setBranches([
                      ...branches,
                      {
                        id: `branch-${Date.now()}`,
                        code,
                        name: `Bafoussam Central (${code})`,
                        region: 'West',
                        city: 'Bafoussam',
                        isHeadquarters: false,
                        vaultBalance: 10000000,
                        vaultCashLimit: 40000000,
                        loanApprovalLimit: 1500000,
                        savingsMobilized: 0,
                        loanPortfolio: 0,
                        par30Pct: 0,
                        activeClients: 0,
                      },
                    ]);
                    notify(`Branch ${code} created and vault ledger account provisioned.`);
                  }}
                  className="px-4 py-2 rounded-xl bg-petrol text-white text-sm font-semibold"
                >
                  + Create Branch
                </button>
              </div>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Branch</th>
                    <th className="p-3">Vault Cash</th>
                    <th className="p-3">Loan Approval Ceiling</th>
                    <th className="p-3">PAR 30</th>
                    <th className="p-3 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {branches.map((b) => (
                    <tr key={b.id}>
                      <td className="p-3 font-medium">{b.name} ({b.code})</td>
                      <td className="p-3">{fmtXaf(b.vaultBalance)}</td>
                      <td className="p-3">{fmtXaf(b.loanApprovalLimit)}</td>
                      <td className="p-3">{b.par30Pct}%</td>
                      <td className="p-3 text-right">
                        <button
                          onClick={() => {
                            setBranches(branches.map((x) => (x.id === b.id ? { ...x, vaultBalance: x.vaultBalance + 5000000 } : x)));
                            notify(`HQ transferred 5,000,000 FCFA to ${b.code} Vault via Inter-Branch Clearing.`);
                          }}
                          className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-sky-50 text-petrol text-xs font-semibold"
                        >
                          <ArrowRightLeft size={13} /> Fund +5M
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- SAVINGS PRODUCTS ---------------- */}
          {activeNav === 'savings' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <div className="flex items-center justify-between">
                <div>
                  <h3 className="font-bold text-lg">MFI Savings Products Studio</h3>
                  <p className="text-xs text-slate-500">
                    {isHq ? 'HQ manages catalog rates, lock-ins, and penalties.' : 'Read-only view of active savings products for your branch.'}
                  </p>
                </div>
                {isHq && (
                  <button
                    onClick={() => {
                      setProducts([
                        ...products,
                        {
                          id: `sp-${Date.now()}`,
                          code: `SAV-YTH`,
                          name: 'Youth Future Savings',
                          type: 'Goal Savings',
                          annualRatePct: 6.0,
                          compounding: 'MONTHLY',
                          minOpeningDeposit: 5000,
                          lockInMonths: 12,
                          earlyPenaltyPct: 1.5,
                          active: true,
                        },
                      ]);
                      notify('New savings product published to all branches.');
                    }}
                    className="px-4 py-2 rounded-xl bg-petrol text-white text-sm font-semibold"
                  >
                    + New Savings Product
                  </button>
                )}
              </div>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Product</th>
                    <th className="p-3">Type</th>
                    <th className="p-3">Annual Rate</th>
                    <th className="p-3">Compounding</th>
                    <th className="p-3">Lock-In / Penalty</th>
                    <th className="p-3">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {products.map((p) => (
                    <tr key={p.id}>
                      <td className="p-3 font-semibold">{p.name} <span className="text-xs text-slate-400">({p.code})</span></td>
                      <td className="p-3">{p.type}</td>
                      <td className="p-3 font-bold text-emerald-700">{p.annualRatePct.toFixed(2)}% p.a.</td>
                      <td className="p-3">{p.compounding}</td>
                      <td className="p-3">{p.lockInMonths > 0 ? `${p.lockInMonths}M / ${p.earlyPenaltyPct}%` : 'Flexible'}</td>
                      <td className="p-3">
                        <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-emerald-100 text-emerald-800">
                          {p.active ? 'Active' : 'Paused'}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- CLIENTS & BRANCH POS ---------------- */}
          {activeNav === 'clients' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <h3 className="font-bold text-lg">Clients, KYC & Branch Counter POS</h3>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Client</th>
                    <th className="p-3">Branch</th>
                    <th className="p-3">KYC</th>
                    <th className="p-3">Wallet</th>
                    <th className="p-3">Goal Savings</th>
                    <th className="p-3 text-right">POS Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {scopedClients.map((c) => (
                    <tr key={c.id}>
                      <td className="p-3 font-semibold">{c.fullName}<div className="text-xs text-slate-400">{c.clientCode}</div></td>
                      <td className="p-3">{branchName(c.branchId)}</td>
                      <td className="p-3">
                        <span className={`px-2 py-0.5 rounded-full text-xs font-bold ${c.kycStatus === 'VERIFIED' ? 'bg-emerald-100 text-emerald-700' : 'bg-amber-100 text-amber-800'}`}>
                          {c.kycStatus}
                        </span>
                      </td>
                      <td className="p-3">{fmtXaf(c.walletBalance)}</td>
                      <td className="p-3 font-semibold text-petrol">{fmtXaf(c.totalGoalSavings)} ({c.goalsCount})</td>
                      <td className="p-3 text-right space-x-2">
                        {c.kycStatus === 'PENDING' && (
                          <button
                            onClick={() => {
                              setClients(clients.map((x) => (x.id === c.id ? { ...x, kycStatus: 'VERIFIED' } : x)));
                              notify(`KYC verified for ${c.fullName}.`);
                            }}
                            className="px-2.5 py-1 rounded-lg bg-emerald-600 text-white text-xs font-semibold"
                          >
                            Approve KYC
                          </button>
                        )}
                        <button
                          onClick={() => {
                            setClients(clients.map((x) => (x.id === c.id ? { ...x, walletBalance: x.walletBalance + 50000 } : x)));
                            notify(`Branch POS Cash-In +50,000 FCFA posted for ${c.fullName}.`);
                          }}
                          className="px-2.5 py-1 rounded-lg bg-petrol text-white text-xs font-semibold"
                        >
                          +50K Cash-In
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- COLLECTORS & EOD ---------------- */}
          {activeNav === 'collectors' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <h3 className="font-bold text-lg">Daily Collectors & End-of-Day Vault Reconciliation</h3>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Collector</th>
                    <th className="p-3">Branch / Zone</th>
                    <th className="p-3">Cash-in-Hand / Limit</th>
                    <th className="p-3">EOD Status</th>
                    <th className="p-3 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {scopedCollectors.map((col) => (
                    <tr key={col.id}>
                      <td className="p-3 font-semibold">{col.fullName}<div className="text-xs text-slate-400">{col.code}</div></td>
                      <td className="p-3">{branchName(col.branchId)} · {col.zone}</td>
                      <td className="p-3">{fmtXaf(col.cashInHand)} / {fmtXaf(col.dailyFloatLimit)}</td>
                      <td className="p-3">
                        <span className={`px-2 py-0.5 rounded-full text-xs font-bold ${
                          col.eodStatus === 'VERIFIED'
                            ? 'bg-emerald-100 text-emerald-800'
                            : col.eodStatus === 'SUBMITTED'
                              ? 'bg-amber-100 text-amber-800'
                              : 'bg-slate-100 text-slate-700'
                        }`}>
                          {col.eodStatus}
                        </span>
                      </td>
                      <td className="p-3 text-right">
                        {col.eodStatus === 'SUBMITTED' && (
                          <button
                            onClick={() => {
                              setCollectors(collectors.map((x) => (x.id === col.id ? { ...x, eodStatus: 'VERIFIED', cashInHand: 0 } : x)));
                              notify(`EOD Cash verified for ${col.fullName} and swept into ${branchName(col.branchId)} Vault.`);
                            }}
                            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-lg bg-emerald-600 text-white text-xs font-semibold"
                          >
                            <CheckCircle2 size={13} /> Verify EOD & Sweep
                          </button>
                        )}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- LOANS & CREDIT COMMITTEE ---------------- */}
          {activeNav === 'loans' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <h3 className="font-bold text-lg">Loans & HQ Credit Committee Escalation</h3>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Client</th>
                    <th className="p-3">Branch</th>
                    <th className="p-3">Product</th>
                    <th className="p-3">Amount</th>
                    <th className="p-3">Status</th>
                    <th className="p-3 text-right">Approval</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {scopedLoans.map((l) => {
                    const needsHq = l.status === 'PENDING_HQ_COMMITTEE';
                    return (
                      <tr key={l.id}>
                        <td className="p-3 font-semibold">{l.clientName}</td>
                        <td className="p-3">{branchName(l.branchId)}</td>
                        <td className="p-3">{l.productName}</td>
                        <td className="p-3 font-bold">{fmtXaf(l.amount)}</td>
                        <td className="p-3">
                          <span className={`px-2 py-0.5 rounded-full text-xs font-bold ${
                            needsHq
                              ? 'bg-rose-100 text-rose-800'
                              : l.status === 'PENDING_BRANCH'
                                ? 'bg-amber-100 text-amber-800'
                                : 'bg-emerald-100 text-emerald-800'
                          }`}>
                            {l.status}
                          </span>
                        </td>
                        <td className="p-3 text-right">
                          {l.status === 'PENDING_BRANCH' || l.status === 'PENDING_HQ_COMMITTEE' ? (
                            needsHq && !isHq ? (
                              <span className="inline-flex items-center gap-1 text-xs text-rose-600 font-semibold">
                                <AlertTriangle size={13} /> HQ Only
                              </span>
                            ) : (
                              <button
                                onClick={() => {
                                  setLoans(loans.map((x) => (x.id === l.id ? { ...x, status: 'ACTIVE' } : x)));
                                  notify(`Loan ${fmtXaf(l.amount)} approved & disbursed to ${l.clientName}.`);
                                }}
                                className="px-3 py-1.5 rounded-lg bg-emerald-600 text-white text-xs font-semibold"
                              >
                                Approve & Disburse
                              </button>
                            )
                          ) : (
                            <span className="text-xs text-slate-400">DPD: {l.daysPastDue}d</span>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- INSURANCE ---------------- */}
          {activeNav === 'insurance' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <h3 className="font-bold text-lg">Insurance Policies & Claims</h3>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Policy</th>
                    <th className="p-3">Client / Branch</th>
                    <th className="p-3">Product</th>
                    <th className="p-3">Coverage</th>
                    <th className="p-3">Claim</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {scopedInsurance.map((i) => (
                    <tr key={i.id}>
                      <td className="p-3 font-semibold">{i.policyNumber}</td>
                      <td className="p-3">{i.clientName} ({branchName(i.branchId)})</td>
                      <td className="p-3">{i.productName}</td>
                      <td className="p-3">{fmtXaf(i.coverage)}</td>
                      <td className="p-3">{i.claimPendingAmount ? `Pending: ${fmtXaf(i.claimPendingAmount)}` : '—'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- TREASURY & DOUBLE-ENTRY LEDGER ---------------- */}
          {activeNav === 'ledger' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-4">
              <h3 className="font-bold text-lg">Double-Entry Trial Balance (Float vs. Revenue Segregated)</h3>
              <table className="w-full text-sm">
                <thead className="bg-slate-50 text-slate-600 text-left">
                  <tr>
                    <th className="p-3">Account Code</th>
                    <th className="p-3">Name</th>
                    <th className="p-3">Type</th>
                    <th className="p-3">Scope</th>
                    <th className="p-3 text-right">Balance</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {INITIAL_LEDGER.filter((a) => !activeBranchId || a.branchId === null || a.branchId === activeBranchId).map((a) => (
                    <tr key={a.code}>
                      <td className="p-3 font-mono text-xs">{a.code}</td>
                      <td className="p-3 font-semibold">{a.name}</td>
                      <td className="p-3 text-xs">{a.type}</td>
                      <td className="p-3 text-xs">{branchName(a.branchId)}</td>
                      <td className="p-3 text-right font-semibold">{fmtXaf(a.balance)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          {/* ---------------- STAFF & SETTINGS ---------------- */}
          {activeNav === 'settings' && (
            <div className="bg-white rounded-2xl border border-slate-200 p-6 space-y-3">
              <h3 className="font-bold text-lg">{isHq ? 'Platform Settings & RBAC Matrix' : 'Branch Settings'}</h3>
              <p className="text-sm text-slate-600">
                Hosting Mode: <strong>On-Premise Self-Hosted (Docker / PostgreSQL 16)</strong> · Zero Supabase
              </p>
              <p className="text-sm text-slate-600">
                Active AI Advisor Mode: <strong>Deterministic Local / Optional Ollama or Gemini</strong>
              </p>
              <p className="text-sm text-slate-600">
                Operating Currency: <strong>XAF (Locked Single-Currency)</strong>
              </p>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}

function KpiCard({ label, value, sub, color }: { label: string; value: string; sub: string; color: string }) {
  return (
    <div className={`${color} text-white rounded-2xl p-5 shadow-sm`}>
      <div className="text-xs uppercase tracking-wider text-white/80 font-semibold">{label}</div>
      <div className="text-2xl font-black mt-1">{value}</div>
      <div className="text-xs text-white/75 mt-1">{sub}</div>
    </div>
  );
}
