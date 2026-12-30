"use client";
import { useCallback, useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";
import { useAdminRealtimeRefresh } from "@/lib/useAdminRealtimeRefresh";

type Distribution = { id: string; investor_name: string; investor_email: string; project_name: string; amount: number; currency: string; distribution_date: string; status: string; description?: string | null };
export default function AdminDistributionsManager() {
  const [rows, setRows] = useState<Distribution[]>([]);
  const [message, setMessage] = useState("");
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [loadError, setLoadError] = useState("");
  const load = useCallback(async () => {
    const db = getSupabaseBrowserClient();
    if (!db) { setMessage("Distribution records are temporarily unavailable."); setLoading(false); return; }
    setLoading(true);
    const { data, error } = await db.rpc("admin_list_investment_distributions");
    if (error) {
      setRows([]);
      setLoadError(error.code === "PGRST202" || error.code === "42883" || /admin_list_investment_distributions|schema cache/i.test(error.message)
        ? "The distribution database service has not been installed in this environment yet. The screen is ready, but records and actions will appear after the required database functions are added."
        : `Unable to load distribution records: ${error.message}`);
    } else { setRows((data || []) as Distribution[]); setMessage(""); setLoadError(""); }
    setLoading(false);
  }, []);
    useAdminRealtimeRefresh(["investment_distributions"], () => { void load(); });
useEffect(() => { void load(); }, [load]);

  async function changeStatus(row: Distribution, status: "Approved" | "Cancelled") {
    if (!window.confirm(`Are you sure you want to ${status.toLowerCase()} this ${row.currency} ${Number(row.amount).toLocaleString()} distribution?`)) return;
    const db = getSupabaseBrowserClient(); if (!db) return;
    setBusyId(row.id); setMessage("");
    const { error } = await db.rpc("admin_update_distribution_status", { p_distribution_id: row.id, p_status: status });
    setBusyId(null);
    if (error) setMessage(`Distribution action could not be completed: ${error.message}`);
    else setMessage("Success");
    await load();
  }

  async function confirmManualPayment(row: Distribution) {
    const reference = window.prompt("Enter the payment provider or bank transaction reference after independently confirming successful payment:");
    if (!reference || reference.trim().length < 4) return;
    const note = window.prompt("Describe how you independently verified the payment in the provider statement/portal (minimum 20 characters):");
    if (!note || note.trim().length < 20) { setMessage("Please enter payout verification evidence of at least 20 characters. No change was made."); return; }
    if (!window.confirm("Confirm that the provider shows this payout as successful and the amount matches exactly?")) return;
    const db = getSupabaseBrowserClient(); if (!db) return;
    setBusyId(row.id); setMessage("");
    const { error } = await db.rpc("admin_confirm_distribution_payout_manual", {
      p_distribution_id: row.id, p_provider_reference: reference.trim(), p_confirmation_note: note.trim(),
    });
    setBusyId(null);
    if (error) setMessage(`Payout confirmation could not be saved: ${error.message}`);
    else setMessage("Success");
    await load();
  }

  return <section className="admin-panel">
    <div className="admin-panel-head"><div><h3>Investment distributions</h3><p>Approve distributions here. A distribution is not marked Paid until provider confirmation or an independently verified manual confirmation is recorded.</p></div><button className="admin-secondary" type="button" onClick={() => void load()} disabled={loading || !!busyId}>Refresh</button></div>
    {message && <p className="admin-help" role="status">{message}</p>}
    {loadError ? <div className="admin-empty" role="status">{loadError}</div> : loading ? <div className="admin-empty">Loading distribution records…</div> : rows.length === 0 ? <div className="admin-empty">No distribution records are available.</div> : <div className="admin-table-wrap"><table className="admin-table"><thead><tr><th>Investor</th><th>Investment</th><th>Amount</th><th>Date</th><th>Status</th><th>Actions</th></tr></thead><tbody>{rows.map(row => <tr key={row.id}><td><b>{row.investor_name}</b><small>{row.investor_email}</small></td><td>{row.project_name}</td><td>{row.currency} {Number(row.amount).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</td><td>{new Date(row.distribution_date).toLocaleDateString()}</td><td>{row.status}</td><td className="admin-row-actions">{row.status === "Draft" && <button type="button" disabled={!!busyId} onClick={() => void changeStatus(row, "Approved")}>Approve</button>}{row.status === "Approved" && <><button type="button" disabled={!!busyId} onClick={() => void confirmManualPayment(row)}>Confirm verified payout</button><button type="button" disabled={!!busyId} onClick={() => void changeStatus(row, "Cancelled")}>Cancel</button></>}</td></tr>)}</tbody></table></div>}
    <p className="admin-help">Automatic payout confirmation is reserved for a deployed, verified provider callback. Manual confirmation requires an independently checked provider record; uploaded screenshots alone do not establish payment.</p>
  </section>;
}
