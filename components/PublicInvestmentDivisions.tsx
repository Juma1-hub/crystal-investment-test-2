"use client";
import { useEffect, useState } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

type Division = { id: string; title?: string; division: string; summary: string; image_url?: string | null };
const divisionImages: Record<string, string> = {
  "Energy & Petroleum": "https://images.unsplash.com/photo-1497435334941-8c899ee9e8e9?auto=format&fit=crop&w=1200&q=85",
  "Agriculture & Agribusiness": "https://images.unsplash.com/photo-1500382017468-9049fed747ef?auto=format&fit=crop&w=1200&q=85",
  "Real Estate": "https://images.unsplash.com/photo-1486406146926-c627a92ad1ab?auto=format&fit=crop&w=1200&q=85",
  "Mining": "https://images.unsplash.com/photo-1516937941344-00b4e0337589?auto=format&fit=crop&w=1200&q=85",
  "Shipping": "https://images.unsplash.com/photo-1494412519320-aa613dfb7738?auto=format&fit=crop&w=1200&q=85",
  "Technology": "https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1200&q=85",
  "Global Markets": "https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?auto=format&fit=crop&w=1200&q=85",
  "General Investments": "https://images.unsplash.com/photo-1460925895917-afdab827c52f?auto=format&fit=crop&w=1200&q=85",
};
const requiredDivisions = [
  { label: "Energy & Petroleum", aliases: ["Energy & Petroleum"] },
  { label: "Agriculture & Agribusiness", aliases: ["Agriculture & Agribusiness"] },
  { label: "Real Estate", aliases: ["Real Estate", "Real Estate & Infrastructure"] },
  { label: "Mining", aliases: ["Mining", "Mining & Minerals"] },
  { label: "Shipping", aliases: ["Shipping", "Shipping & Logistics"] },
  { label: "Technology", aliases: ["Technology", "Technology & Innovation"] },
  { label: "Global Markets", aliases: ["Global Markets", "Global Markets & Securities"] },
  { label: "General Investments", aliases: ["General Investments", "General Investments & Acquisitions"] },
];

export default function PublicInvestmentDivisions() {
  const [rows, setRows] = useState<Division[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  useEffect(() => {
    let live = true;
    const db = getSupabaseBrowserClient();
    if (!db) { setError(true); setLoading(false); return; }
    void db.rpc("crystal_get_public_investment_divisions").then(({ data, error: rpcError }) => {
      if (!live) return;
      if (rpcError || !Array.isArray(data)) setError(true);
      else setRows(data as Division[]);
      setLoading(false);
    });
    return () => { live = false; };
  }, []);
  if (loading) return <div className="opportunity-grid" aria-live="polite"><article className="op-card"><div className="op-content"><p>Loading investment divisions…</p></div></article></div>;
  if (error) return <div className="admin-empty" role="status">Investment division information is temporarily unavailable.</div>;
  const byName = new Map(rows.map((row) => [row.division, row]));
  const ordered = requiredDivisions.map((item) => {
    const row = item.aliases.map((name) => byName.get(name)).find(Boolean);
    return row ? { ...row, displayName: item.label } : null;
  });
  if (ordered.some((row) => !row)) return <div className="admin-empty" role="status">Investment division information is temporarily unavailable.</div>;
  return <div className="opportunity-grid division-image-grid">{ordered.map((entry, index) => {
    const row = entry as Division & { displayName: string };
    const image = row.image_url || divisionImages[row.division] || divisionImages[row.displayName];
    return <article className="op-card division-image-card" key={row.id}>
      <div className="op-image" role="img" aria-label={`${row.division} investment division`} style={{ backgroundImage: `linear-gradient(0deg,rgba(14,39,31,.48),rgba(14,39,31,.04)),url("${image}")` }} />
      <div className="op-content"><div className="tag">Division {String(index + 1).padStart(2, "0")}</div><h3>{row.displayName}</h3><p>{row.summary}</p></div>
    </article>;
  })}</div>;
}
