"use client";
import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Balance = { currency: string; available_balance: number; invested_capital: number; accumulated_interest: number; total_account_value: number };
type Income = { currency: string; daily_interest: number; monthly_interest: number; annual_interest: number; latest_accrual_date?: string | null };
const fmt = (n: number, c = "KES") => `${c} ${Number(n).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
export default function InvestorLiveOverview() {
  const [rows, setRows] = useState<Balance[]>([]);
  const [income, setIncome] = useState<Income[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [failed, setFailed] = useState(false);
  const [balanceError, setBalanceError] = useState("");
  const [incomeError, setIncomeError] = useState("");
  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setFailed(true); setBalanceError("The investor database connection is unavailable."); setLoaded(true); return; }
    const [balances, incomeResult] = await Promise.all([
      db.rpc("investor_get_account_balances_v2"),
      db.rpc("investor_get_income_period_summary"),
    ]);
    if (balances.error || !Array.isArray(balances.data)) {
      setFailed(true);
      setBalanceError(balances.error?.message || "Account balances could not be loaded.");
      setRows([]);
    } else {
      const returnedRows = balances.data as Balance[];
      setRows(returnedRows.length ? returnedRows : [{ currency: "KES", available_balance: 0, invested_capital: 0, accumulated_interest: 0, total_account_value: 0 }]);
      setFailed(false);
      setBalanceError("");
    }
    if (!incomeResult.error && Array.isArray(incomeResult.data)) {
      setIncome(incomeResult.data as Income[]);
      setIncomeError("");
    } else {
      setIncome([]);
      setIncomeError(incomeResult.error?.message || "Investment income could not be loaded.");
    }
    setLoaded(true);
  }, []);
  useEffect(() => { void load(); const db = getSupabaseBrowserClient(); if (!db) return; const timer = window.setInterval(() => void load(), 30000); return () => window.clearInterval(timer); }, [load]);
  if (!loaded) return <section className="investor-grid"><article className="portal-card income-panel"><p className="portal-empty">Loading…</p></article></section>;
  if (failed) return <section className="investor-grid"><article className="portal-card income-panel"><p className="portal-empty">Account balances are temporarily unavailable: {balanceError}</p><button className="button button-gold" type="button" onClick={() => { setLoaded(false); void load(); }}>Retry</button></article></section>;
  return <section className="investor-grid" aria-label="Investor account values">
    {rows.map(row => {
      const period = income.find(item => item.currency === row.currency);
      return <article className="portal-card income-panel" key={row.currency}>
        <div className="card-heading"><div><span className="eyebrow">{row.currency} ACCOUNT</span><h3>{fmt(row.total_account_value, row.currency)}</h3></div></div>
        <div className="admin-metric-row"><span>Available balance</span><b>{fmt(row.available_balance, row.currency)}</b></div>
        <div className="admin-metric-row"><span>Invested capital</span><b>{fmt(row.invested_capital, row.currency)}</b></div>
        <div className="admin-metric-row"><span>Accumulated investment interest</span><b>{fmt(row.accumulated_interest, row.currency)}</b></div>
        <div className="income-period-grid"><div><small>Daily interest</small><b>{period ? fmt(period.daily_interest, row.currency) : incomeError ? "Unavailable" : fmt(0, row.currency)}</b></div><div><small>Monthly interest</small><b>{period ? fmt(period.monthly_interest, row.currency) : incomeError ? "Unavailable" : fmt(0, row.currency)}</b></div><div><small>Annual interest</small><b>{period ? fmt(period.annual_interest, row.currency) : incomeError ? "Unavailable" : fmt(0, row.currency)}</b></div></div>
        {incomeError && <small role="status">Income data unavailable: {incomeError}</small>}
        {period?.latest_accrual_date && <small>Latest accrual: {new Date(`${period.latest_accrual_date}T00:00:00`).toLocaleDateString()}</small>}
      </article>;
    })}
  </section>;
}
