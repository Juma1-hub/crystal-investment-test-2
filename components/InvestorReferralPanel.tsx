"use client";
import { useEffect, useMemo, useState } from "react";
import { Copy, Users, Wallet, Clock3, Share2, CheckCircle2 } from "lucide-react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type ReferralRow = { id: string; referred_investor_id: string; created_at: string };
type CommissionRow = { id: string; referred_investor_id: string; eligible_earnings: number; commission_amount: number; currency: string; status: string; created_at: string };
const money = (amount: number, currency: string) => `${currency} ${Number(amount).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

export default function InvestorReferralPanel() {
  const [code, setCode] = useState("");
  const [referrals, setReferrals] = useState<ReferralRow[]>([]);
  const [commissions, setCommissions] = useState<CommissionRow[]>([]);
  const [notice, setNotice] = useState("");
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState("");
  const [link, setLink] = useState("");

  useEffect(() => {
    let active = true;
    const load = async () => {
      const db = getSupabaseBrowserClient();
      if (!db) { if (active) { setLoadError("The referral service is unavailable. Please sign in again."); setLoading(false); } return; }
      const { data: auth, error: authError } = await db.auth.getUser();
      if (authError || !auth.user) { if (active) { setLoadError("Your session has expired. Please sign in again."); setLoading(false); } return; }
      const [profile, relationshipResult, commissionResult] = await Promise.all([
        db.from("investor_profiles").select("referral_code").eq("id", auth.user.id).maybeSingle(),
        db.from("referral_relationships").select("id,referred_investor_id,created_at").eq("referrer_id", auth.user.id).order("created_at", { ascending: false }),
        db.from("referral_commissions").select("id,referred_investor_id,eligible_earnings,commission_amount,currency,status,created_at").eq("referrer_id", auth.user.id).order("created_at", { ascending: false }),
      ]);
      if (!active) return;
      if (profile.error || relationshipResult.error || commissionResult.error) {
        setLoadError(`Referral information could not be loaded: ${profile.error?.message || relationshipResult.error?.message || commissionResult.error?.message}`); setLoading(false); return;
      }
      setCode(profile.data?.referral_code || "");
      setReferrals((relationshipResult.data || []) as ReferralRow[]);
      setCommissions((commissionResult.data || []) as CommissionRow[]);
      setLoadError(""); setLoading(false);
    };
    void load();
    const db = getSupabaseBrowserClient();
    const refresh = () => { if (active) void load(); };
    const channel = db?.channel("crystal-investor-referrals")
      .on("postgres_changes", { event: "*", schema: "public", table: "referral_relationships" }, refresh)
      .on("postgres_changes", { event: "*", schema: "public", table: "referral_commissions" }, refresh)
      .subscribe();
    const timer = window.setInterval(refresh, 30000);
    return () => { active = false; window.clearInterval(timer); if (db && channel) void db.removeChannel(channel); };
  }, []);

  useEffect(() => {
    if (typeof window !== "undefined" && code) setLink(`${window.location.origin}/register?ref=${encodeURIComponent(code)}`);
  }, [code]);

  const totals = useMemo(() => {
    const currencies = [...new Set(commissions.map((row) => row.currency))];
    return currencies.map((currency) => ({
      currency,
      pending: commissions.filter((row) => row.currency === currency && row.status === "pending").reduce((sum, row) => sum + Number(row.commission_amount || 0), 0),
      approved: commissions.filter((row) => row.currency === currency && ["approved", "paid"].includes(row.status)).reduce((sum, row) => sum + Number(row.commission_amount || 0), 0),
    }));
  }, [commissions]);

  async function copy() {
    if (!link) { setNotice("Your referral link is not available yet."); return; }
    try { await navigator.clipboard.writeText(link); setNotice("Referral link copied."); }
    catch { setNotice("Could not copy the referral link. Please copy it manually."); }
  }

  if (loading) return <div className="portal-card section-card referral-panel"><p className="portal-empty">Loading referral information…</p></div>;
  if (loadError) return <div className="portal-card section-card referral-panel"><h2>Referral programme</h2><p className="action-result failed" role="status">{loadError}</p></div>;

  return <div className="portal-card section-card referral-panel">
    <div className="card-heading"><div><span className="eyebrow">INVESTOR REFERRALS</span><h2>Referral programme</h2></div><Share2 size={22} /></div>
    <p className="section-intro">Share your personal referral code. Eligible commission is 20% of referred investors’ verified investment-interest earnings only. Deposits, principal and unverified earnings do not qualify.</p>
    <div className="referral-link-box"><div><small>YOUR REFERRAL CODE</small><strong>{code || "Not available"}</strong><span>{link || "A referral link is not available for this account."}</span></div><button type="button" className="button button-gold" onClick={() => void copy()} disabled={!link}><Copy size={15} /> Copy link</button></div>
    <div className="referral-stats"><article><Users size={18} /><small>Total referrals</small><strong>{referrals.length}</strong></article><article><Wallet size={18} /><small>Referred investors with commission records</small><strong>{new Set(commissions.map((row) => row.referred_investor_id)).size}</strong></article><article><Clock3 size={18} /><small>Commission entries</small><strong>{commissions.length}</strong></article></div>
    <section className="referral-commission-summary"><h3>Commission summary</h3><p>Balances are kept separate by currency.</p>{totals.length === 0 ? <p className="portal-empty">No commission records are available yet.</p> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Currency</th><th>Pending commission</th><th>Approved / paid</th></tr></thead><tbody>{totals.map((row) => <tr key={row.currency}><td><b>{row.currency}</b></td><td>{money(row.pending, row.currency)}</td><td>{money(row.approved, row.currency)}</td></tr>)}</tbody></table></div>}</section>
    <section className="referral-history"><h3>Referral relationships</h3>{referrals.length === 0 ? <p className="portal-empty">No referrals have been recorded yet.</p> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Referral</th><th>Date joined</th><th>Commission records</th></tr></thead><tbody>{referrals.map((row, index) => <tr key={row.id}><td>Referred investor {index + 1}</td><td>{new Date(row.created_at).toLocaleDateString()}</td><td>{commissions.filter((commission) => commission.referred_investor_id === row.referred_investor_id).length}</td></tr>)}</tbody></table></div>}</section>
    <section className="referral-history"><h3>Commission history</h3>{commissions.length === 0 ? <p className="portal-empty">Verified eligible commissions will appear here.</p> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Date</th><th>Eligible interest earnings</th><th>Commission (20%)</th><th>Status</th></tr></thead><tbody>{commissions.map((row) => <tr key={row.id}><td>{new Date(row.created_at).toLocaleDateString()}</td><td>{money(Number(row.eligible_earnings), row.currency)}</td><td><b>{money(Number(row.commission_amount), row.currency)}</b></td><td><span className={`admin-pill ${row.status}`}>{row.status}</span></td></tr>)}</tbody></table></div>}</section>
    {notice && <p className={`action-result ${notice === "Referral link copied." ? "success" : "failed"}`} role="status">{notice}</p>}
    <div className="referral-note"><CheckCircle2 size={16} /><span>Commissions are based only on verified realised investment-interest earnings, never deposits, principal or unverified projections.</span></div>
  </div>;
}
