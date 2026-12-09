"use client";
import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Balance = { currency: string; available_balance: number; invested_capital: number; accumulated_interest: number; total_account_value: number };
type DailyIncome = { currency: string; latest_accrual_date: string | null; latest_daily_income: number; total_recorded_income: number };
const fmt = (n: number, c: string) => `${c} ${Number(n || 0).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
const zeroBalance: Balance = { currency: "KES", available_balance: 0, invested_capital: 0, accumulated_interest: 0, total_account_value: 0 };
const zeroIncome: DailyIncome = { currency: "KES", latest_accrual_date: null, latest_daily_income: 0, total_recorded_income: 0 };
const reservedStatuses = ["pending", "submitted", "under review", "under_review", "approved", "processing"];

export default function InvestorLiveOverview() {
  const [rows, setRows] = useState<Balance[]>([]);
  const [dailyRows, setDailyRows] = useState<DailyIncome[]>([]);
  const [loaded, setLoaded] = useState(false);
  const [failed, setFailed] = useState(false);
  const [dailyFailed, setDailyFailed] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);

  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setFailed(true); setLoaded(true); setDailyFailed(true); return; }

    // Prefer the reservation-aware RPC. The v1 fallback is still available in the
    // live database; subtract this investor's outstanding withdrawal reservations
    // before presenting its available balance.
    let balanceRows: Balance[] | null = null;
    const v2 = await db.rpc("investor_get_account_balances_v2");
    if (!v2.error && Array.isArray(v2.data)) {
      balanceRows = v2.data as Balance[];
    } else {
      const v1 = await db.rpc("investor_get_account_balances");
      if (!v1.error && Array.isArray(v1.data)) {
        balanceRows = v1.data as Balance[];
        const [withdrawalsResult, allocationsResult] = await Promise.all([
          db.from("withdrawal_requests").select("amount,currency,status").in("status", ["pending", "submitted", "under review", "under_review", "approved", "processing"]),
          db.from("investment_allocations").select("amount,currency,status").eq("status", "pending"),
        ]);
        if (!withdrawalsResult.error && !allocationsResult.error) {
          const reservedByCurrency = new Map<string, number>();
          for (const request of withdrawalsResult.data || []) {
            const currency = String(request.currency || "KES");
            if (!reservedStatuses.includes(String(request.status || "").toLowerCase())) continue;
            reservedByCurrency.set(currency, (reservedByCurrency.get(currency) || 0) + Number(request.amount || 0));
          }
          for (const allocation of allocationsResult.data || []) {
            const currency = String(allocation.currency || "KES");
            reservedByCurrency.set(currency, (reservedByCurrency.get(currency) || 0) + Number(allocation.amount || 0));
          }
          balanceRows = balanceRows.map(row => ({
            ...row,
            available_balance: Math.max(0, Number(row.available_balance || 0) - (reservedByCurrency.get(row.currency) || 0)),
          }));
        } else {
          // Do not show an overstated spendable balance if reservations cannot be read.
          balanceRows = null;
        }
      }
    }

    const income = await db.rpc("investor_get_daily_income_summary");
    if (balanceRows !== null) {
      setRows(balanceRows.length ? balanceRows : [zeroBalance]);
      setFailed(false);
    } else {
      setFailed(true);
    }
    if (!income.error && Array.isArray(income.data)) {
      setDailyRows(income.data as DailyIncome[]);
      setDailyFailed(false);
    } else {
      setDailyRows([]);
      setDailyFailed(true);
    }
    setLoaded(true);
  }, []);

  useEffect(() => {
    const db = getSupabaseBrowserClient();
    void load();
    const timer = window.setInterval(() => void load(), 30000);
    const channel = db?.channel("investor-account-values-live")
      .on("postgres_changes", { event: "*", schema: "public", table: "investor_ledger_entries" }, () => void load())
      .on("postgres_changes", { event: "*", schema: "public", table: "investment_allocations" }, () => void load())
      .on("postgres_changes", { event: "*", schema: "public", table: "investment_daily_accruals" }, () => void load())
      .on("postgres_changes", { event: "*", schema: "public", table: "withdrawal_requests" }, () => void load())
      .subscribe();
    return () => { window.clearInterval(timer); if (db && channel) void db.removeChannel(channel); };
  }, [load, reloadKey]);

  if (!loaded) return <section className="investor-grid" aria-label="Investor account values"><article className="portal-card income-panel"><p className="portal-empty">Loading account balances…</p></article></section>;
  if (failed) return <section className="investor-grid" aria-label="Investor account values"><article className="portal-card income-panel"><p className="portal-empty">Your balance is temporarily unavailable. Please try again or contact support through your Support inbox.</p><button className="admin-secondary" type="button" onClick={() => { setLoaded(false); setReloadKey(value => value + 1); }}>Refresh balances</button></article></section>;

  const kesRow = rows.find(row => row.currency === "KES") || zeroBalance;
  const displayRows = [kesRow, ...rows.filter(row => row.currency !== "KES")];
  return <section className="investor-grid" aria-label="Investor account values">
    {displayRows.map(row => {
      const income = dailyRows.find(item => item.currency === row.currency) || (row.currency === "KES" ? zeroIncome : null);
      return <article className="portal-card income-panel" key={row.currency}>
        <div className="card-heading"><div><span className="eyebrow">{row.currency} ACCOUNT</span><h3>{fmt(row.total_account_value, row.currency)}</h3></div></div>
        <div className="admin-metric-row"><span>Available balance</span><b>{fmt(row.available_balance, row.currency)}</b></div>
        <div className="admin-metric-row"><span>Invested capital</span><b>{fmt(row.invested_capital, row.currency)}</b></div>
        <div className="admin-metric-row"><span>Accumulated earnings</span><b>{fmt(row.accumulated_interest, row.currency)}</b></div>
        {dailyFailed ? <p className="admin-help">Daily income details are temporarily unavailable.</p> : <>
          <div className="admin-metric-row"><span>Latest daily income{income?.latest_accrual_date ? ` · ${new Date(`${income.latest_accrual_date}T00:00:00`).toLocaleDateString()}` : ""}</span><b>{fmt(Number(income?.latest_daily_income || 0), row.currency)}</b></div>
          <div className="admin-metric-row"><span>Total recorded daily income</span><b>{fmt(Number(income?.total_recorded_income || 0), row.currency)}</b></div>
        </>}
      </article>;
    })}
  </section>;
}
