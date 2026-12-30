"use client";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import { getSupabaseBrowserClient } from "@/lib/supabase";
import { useAdminRealtimeRefresh } from "@/lib/useAdminRealtimeRefresh";

type SiteSettings = { contactEmail: string; supportEmail: string; contactPhone: string; supportPhone: string; headquarters: string; physicalAddress: string; defaultCurrency: string; footerTagline: string };
type SiteContent = { homeEyebrow: string; homeDescription: string; aboutIntro: string; opportunitiesIntro: string };
const defaultSettings: SiteSettings = { contactEmail: "", supportEmail: "", contactPhone: "", supportPhone: "", headquarters: "Kenya", physicalAddress: "", defaultCurrency: "KES", footerTagline: "Investing Today. Building Tomorrow." };
const defaultContent: SiteContent = {
  homeEyebrow: "A considered approach to investing",
  homeDescription: "We explore investment opportunities across sectors and markets, guided by disciplined evaluation, thoughtful capital allocation and a long-term perspective.",
  aboutIntro: "Headquartered in Kenya, Crystal Investments explores relevant opportunities around the world, across a diverse range of industries and markets.",
  opportunitiesIntro: "We consider opportunities worldwide, from operating businesses and real assets to infrastructure, technology and eligible financial markets."
};

export default function AdminSiteManager({ mode }: { mode: "settings" | "content" }) {
  const [settings, setSettings] = useState<SiteSettings>(defaultSettings);
  const [content, setContent] = useState<SiteContent>(defaultContent);
  const [saved, setSaved] = useState("");
  const [busy, setBusy] = useState(false);
  const [dirty, setDirty] = useState(false);

  const load = useCallback(async (force = false) => {
    if (dirty && !force) return;
    const db = getSupabaseBrowserClient();
    if (!db) { setSaved("Supabase connection is unavailable."); return; }
    const key = mode === "settings" ? "platform_settings" : "website_content";
    const { data, error } = await db.rpc("admin_get_site_configuration", { p_key: key });
    if (error) { setSaved(`Configuration could not be loaded: ${error.message}`); return; }
    if (mode === "settings" && data) setSettings({ ...defaultSettings, ...(data as Partial<SiteSettings>), defaultCurrency: "KES" });
    if (mode === "content" && data) setContent({ ...defaultContent, ...(data as Partial<SiteContent>) });
    setDirty(false); setSaved("");
  }, [mode, dirty]);

  useAdminRealtimeRefresh(["crystal_site_configuration"], () => { void load(); });
  useEffect(() => { void load(); }, [load]);

  async function save(key: "platform_settings" | "website_content", value: SiteSettings | SiteContent) {
    const db = getSupabaseBrowserClient();
    if (!db) { setSaved("Supabase connection is unavailable."); return; }
    setBusy(true); setSaved("");
    const safeValue = key === "platform_settings" ? { ...(value as SiteSettings), defaultCurrency: "KES" } : value;
    const { error } = await db.rpc("admin_save_site_configuration", { p_key: key, p_value: safeValue });
    setBusy(false);
    if (error) { setSaved(`Configuration could not be saved: ${error.message}`); return; }
    setDirty(false);
    window.dispatchEvent(new Event("crystal-site-configuration-change"));
    await load(true);
    setSaved("Changes saved to the database.");
  }
  function submitSettings(e: FormEvent<HTMLFormElement>) { e.preventDefault(); void save("platform_settings", settings); }
  function submitContent(e: FormEvent<HTMLFormElement>) { e.preventDefault(); void save("website_content", content); }

  if (mode === "settings") return <section className="admin-panel admin-site-manager"><h3>Platform settings</h3><p className="admin-help">Changes are securely saved and available across the platform. The default currency remains KES.</p><form className="admin-site-form" onSubmit={submitSettings}>
    <label>Investor relations email<input type="email" value={settings.contactEmail} onChange={e => { setDirty(true); setSettings({ ...settings, contactEmail: e.target.value }); }}/></label>
    <label>Support email<input type="email" value={settings.supportEmail} onChange={e => { setDirty(true); setSettings({ ...settings, supportEmail: e.target.value }); }}/></label>
    <label>Company telephone<input value={settings.contactPhone} onChange={e => { setDirty(true); setSettings({ ...settings, contactPhone: e.target.value }); }}/></label>
    <label>Support telephone<input value={settings.supportPhone} onChange={e => { setDirty(true); setSettings({ ...settings, supportPhone: e.target.value }); }}/></label>
    <label>Headquarters<input value={settings.headquarters} onChange={e => { setDirty(true); setSettings({ ...settings, headquarters: e.target.value }); }}/></label>
    <label className="wide-field">Physical address<input value={settings.physicalAddress} onChange={e => { setDirty(true); setSettings({ ...settings, physicalAddress: e.target.value }); }}/></label>
    <label>Default account currency<input value="KES" readOnly/></label>
    <label className="wide-field">Footer tagline<input value={settings.footerTagline} onChange={e => { setDirty(true); setSettings({ ...settings, footerTagline: e.target.value }); }}/></label>
    <button className="admin-primary" type="submit" disabled={busy}>{busy ? "Saving…" : "Save platform settings"}</button>
  </form>{saved && <p className="action-result" role="status">{saved}</p>}</section>;

  return <section className="admin-panel admin-site-manager"><h3>Website content</h3><p className="admin-help">Approved content is securely saved and published across the platform.</p><form className="admin-site-form" onSubmit={submitContent}>
    <label>Homepage eyebrow<input value={content.homeEyebrow} onChange={e => { setDirty(true); setContent({ ...content, homeEyebrow: e.target.value }); }}/></label>
    <label className="wide-field">Homepage introduction<textarea rows={3} value={content.homeDescription} onChange={e => { setDirty(true); setContent({ ...content, homeDescription: e.target.value }); }}/></label>
    <label className="wide-field">About page introduction<textarea rows={3} value={content.aboutIntro} onChange={e => { setDirty(true); setContent({ ...content, aboutIntro: e.target.value }); }}/></label>
    <label className="wide-field">Opportunities introduction<textarea rows={3} value={content.opportunitiesIntro} onChange={e => { setDirty(true); setContent({ ...content, opportunitiesIntro: e.target.value }); }}/></label>
    <button className="admin-primary" type="submit" disabled={busy}>{busy ? "Saving…" : "Save website content"}</button>
  </form>{saved && <p className="action-result" role="status">{saved}</p>}</section>;
}
