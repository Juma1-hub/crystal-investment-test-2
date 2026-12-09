"use client";
import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Snapshot = { total_platform_balance_kes?: number; transactions_today?: number; signups_today?: number; signins_today?: number; site_traffic_today?: number; unique_visitors_today?: number };
export default function AdminPlatformSnapshot() {
  const [data, setData] = useState<Snapshot | null>(null);
  const [message, setMessage] = useState("");
  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setMessage("Platform totals are temporarily unavailable. Please refresh and try again."); return; }
    const { data: result, error } = await db.rpc("admin_get_platform_analytics");
    if (error) { setData(null); setMessage("Platform totals are temporarily unavailable. Please refresh and try again."); return; }
    const row = Array.isArray(result) ? result[0] : result;
    setData((row || {}) as Snapshot); setMessage("");
  }, []);
  useEffect(() => {
    let active = true;
    void load();
    const db = getSupabaseBrowserClient();
    const timer = window.setInterval(() => { if (active) void load(); }, 30000);
    const channel = db?.channel("supa-admin-platform-snapshot")
      .on("postgres_changes", { event: "*", schema: "public", table: "investor_ledger_entries" }, () => { if (active) void load(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "deposit_requests" }, () => { if (active) void load(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "withdrawal_requests" }, () => { if (active) void load(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "investor_profiles" }, () => { if (active) void load(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_auth_activity_events" }, () => { if (active) void load(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "crystal_site_traffic_events" }, () => { if (active) void load(); })
      .subscribe();
    return () => { active = false; window.clearInterval(timer); if (db && channel) void db.removeChannel(channel); };
  }, [load]);
  const cards = [
    ["Total platform balance", data?.total_platform_balance_kes == null ? "—" : `KES ${Number(data.total_platform_balance_kes).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`],
    ["Transactions today", data?.transactions_today == null ? "—" : Number(data.transactions_today).toLocaleString()],
    ["Site visits today", data?.site_traffic_today == null ? "—" : Number(data.site_traffic_today).toLocaleString()],
    ["Sign-ups today", data?.signups_today == null ? "—" : Number(data.signups_today).toLocaleString()],
    ["Sign-ins today", data?.signins_today == null ? "—" : Number(data.signins_today).toLocaleString()],
  ];
  return <section className="admin-panel admin-platform-snapshot"><div className="admin-panel-head"><div><h3>Live platform snapshot</h3><p>Live Supa Admin overview.</p></div></div>{message && <p className="admin-help" role="status">{message}</p>}<div className="admin-stat-grid">{cards.map(([label, value]) => <article className="admin-stat" key={label}><span>{label}</span><strong>{value}</strong></article>)}</div></section>;
}
