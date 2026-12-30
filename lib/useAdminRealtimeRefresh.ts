"use client";

import { useEffect, useRef } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";

/**
 * Refresh an admin panel when its backing tables change, with a polling
 * fallback for environments where Realtime replication is not enabled.
 */
export function useAdminRealtimeRefresh(
  tables: readonly string[],
  refresh: () => void,
  intervalMs = 30_000,
) {
  const refreshRef = useRef(refresh);
  useEffect(() => { refreshRef.current = refresh; }, [refresh]);
  const tableKey = tables.join("|");

  useEffect(() => {
    const db = getSupabaseBrowserClient();
    if (!db) return;
    let active = true;
    const channelName = `crystal-admin-live-${tableKey.replace(/[^a-z0-9]+/gi, "-")}`;
    let channel = db.channel(channelName);
    for (const table of tableKey.split("|").filter(Boolean)) {
      channel = channel.on(
        "postgres_changes",
        { event: "*", schema: "public", table },
        () => { if (active) refreshRef.current(); },
      );
    }
    channel.subscribe();
    const timer = window.setInterval(() => {
      if (active) refreshRef.current();
    }, intervalMs);
    return () => {
      active = false;
      window.clearInterval(timer);
      void db.removeChannel(channel);
    };
  }, [tableKey, intervalMs]);
}
