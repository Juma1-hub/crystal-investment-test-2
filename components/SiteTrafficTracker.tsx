"use client";
import { useEffect, useRef } from "react";
import { usePathname } from "next/navigation";
import { getSupabaseBrowserClient } from "@/lib/supabase";

export default function SiteTrafficTracker() {
  const pathname = usePathname();
  const sessionId = useRef("");
  useEffect(() => {
    // A page-session identifier stays in memory only; no account or financial data is stored in the browser.
    sessionId.current = crypto.randomUUID();
  }, []);

  useEffect(() => {
    if (!pathname || pathname.startsWith("/admin") || pathname.startsWith("/investor") || pathname.startsWith("/login") || pathname.startsWith("/register")) return;
    const db = getSupabaseBrowserClient();
    if (!db || !sessionId.current) return;
    // The tracking RPC is intentionally database-backed; absent RPCs are ignored until the analytics migration is installed.
    void db.rpc("track_public_site_visit", { p_path: pathname, p_session_id: sessionId.current });
  }, [pathname]);

  useEffect(() => {
    const db = getSupabaseBrowserClient();
    if (!db) return;
    const { data: { subscription } } = db.auth.onAuthStateChange((event) => {
      if (event === "SIGNED_IN") void db.rpc("track_authenticated_sign_in");
      if (event === "SIGNED_UP") void db.rpc("track_authenticated_signup");
    });
    return () => subscription.unsubscribe();
  }, []);
  return null;
}
