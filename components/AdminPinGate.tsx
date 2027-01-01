"use client";
import {FormEvent,useEffect,useRef,useState} from "react";
import {getSupabaseBrowserClient} from "@/lib/supabase";

export default function AdminPinGate({onVerified}:{onVerified:()=>void}){
  const onVerifiedRef=useRef(onVerified);
  onVerifiedRef.current=onVerified;
  const [configured,setConfigured]=useState<boolean|null>(null);
  const [pin,setPin]=useState("");
  const [confirmPin,setConfirmPin]=useState("");
  const [notice,setNotice]=useState("");
  const [lockedUntil,setLockedUntil]=useState("");
  const [busy,setBusy]=useState(false);

  useEffect(()=>{
    let live=true;
    async function load(){
      const db=getSupabaseBrowserClient();
      if(!db){if(live)setNotice("Administrator database connection is unavailable.");return;}
      const {data,error}=await db.rpc("admin_pin_status");
      if(!live)return;
      if(error){setNotice("Administrator PIN security could not be loaded. Please sign in again.");return;}
      if(data?.unlocked){onVerifiedRef.current();return;}
      setConfigured(Boolean(data?.pin_configured));
      if(data?.locked_until)setLockedUntil(data.locked_until);
    }
    void load();
    return()=>{live=false};
  },[]);

  async function submit(e:FormEvent){
    e.preventDefault();
    setNotice("");
    if(!/^[0-9]{8}$/.test(pin)){setNotice("Enter exactly 8 digits.");return;}
    if(configured===false&&pin!==confirmPin){setNotice("The PIN entries do not match.");return;}
    const db=getSupabaseBrowserClient();
    if(!db){setNotice("Administrator database connection is unavailable.");return;}
    setBusy(true);
    // Refresh the Supabase access token before binding the PIN unlock to its
    // session_id claim. This avoids using an older cached JWT after login.
    const {data: refreshed,error: refreshError}=await db.auth.refreshSession();
    if(refreshError||!refreshed.session){
      setBusy(false);
      setNotice("Your administrator login session needs refreshing. Please sign out and sign in again.");
      return;
    }
    if(configured===false){
      const {error}=await db.rpc("admin_pin_set",{p_pin:pin,p_current_pin:null});
      if(error){setBusy(false);setNotice(error.message||"The administrator PIN could not be saved.");return;}
      const {data: setupStatus,error: setupStatusError}=await db.rpc("admin_pin_status");
      if(setupStatusError||!setupStatus?.pin_configured){
        setBusy(false);
        setNotice("The PIN was submitted, but Supabase did not confirm that it was saved. Please sign out and sign in again before retrying.");
        return;
      }
      setConfigured(true);
    }
    const {data,error}=await db.rpc("admin_pin_verify",{p_pin:pin});
    if(error){setBusy(false);setNotice(error.message||"The administrator PIN could not be verified. Please try again.");return;}
    if(data?.verified){
      // Confirm that the database sees this same Auth session as unlocked
      // before rendering the workspace; do not let a client-only success through.
      const {data: status,error: statusError}=await db.rpc("admin_pin_status");
      setBusy(false);
      if(statusError||!status?.unlocked){
        setNotice(status?.session_available===false
          ? "Your Supabase login session is missing its security identifier. Sign out completely, sign in again, and retry."
          : "The PIN was accepted, but Supabase did not confirm the unlock for this login session. Please sign out, sign in again, and retry.");
        return;
      }
      onVerifiedRef.current();
      return;
    }
    setBusy(false);
    if(data?.locked_until){setLockedUntil(data.locked_until);setNotice("Too many incorrect attempts. PIN access is temporarily locked for 15 minutes.");return;}
    if(data?.pin_setup_required){setConfigured(false);setNotice("Create your 8-digit administrator PIN to continue.");return;}
    setNotice(`Incorrect PIN. ${data?.attempts_remaining===undefined?"Please try again.":`${data.attempts_remaining} attempts remaining.`}`);
  }

  if(configured===null)return <main className="investor-shell"><section className="investor-main"><div className="portal-card"><h2>Administrator PIN check unavailable</h2><p role="alert">{notice||"Checking administrator PIN…"}</p></div></section></main>;
  const isSetup=configured===false;
  return <main className="investor-shell"><section className="investor-main"><div className="portal-card" style={{maxWidth:560,margin:"8vh auto"}}>
    <span className="eyebrow">ADMINISTRATOR SECURITY</span>
    <h2>{isSetup?"Create your administrator PIN":"Unlock the Admin Console"}</h2>
    <p>{isSetup?"Create a personal 8-digit PIN. You will need it whenever you enter the Admin Console.":"Enter your personal 8-digit administrator PIN to continue."}</p>
    <form className="portal-form" onSubmit={submit}>
      <label>{isSetup?"New 8-digit PIN":"8-digit administrator PIN"}
        <input type="password" inputMode="numeric" autoComplete="off" pattern="[0-9]{8}" minLength={8} maxLength={8} value={pin} onChange={e=>setPin(e.target.value.replace(/[^0-9]/g,"").slice(0,8))} required/>
      </label>
      {isSetup&&<label>Confirm 8-digit PIN
        <input type="password" inputMode="numeric" autoComplete="off" pattern="[0-9]{8}" minLength={8} maxLength={8} value={confirmPin} onChange={e=>setConfirmPin(e.target.value.replace(/[^0-9]/g,"").slice(0,8))} required/>
      </label>}
      <button className="button button-gold" type="submit" disabled={busy||Boolean(lockedUntil&&new Date(lockedUntil).getTime()>Date.now())}>{busy?(isSetup?"Saving PIN…":"Verifying…"):(isSetup?"Save PIN and continue":"Unlock Admin Console")}</button>
    </form>
    {lockedUntil&&new Date(lockedUntil).getTime()>Date.now()&&<p role="alert">PIN access is locked until {new Date(lockedUntil).toLocaleTimeString()}.</p>}
    {notice&&<p role="alert">{notice}</p>}
    <p className="form-note">If you forget your PIN, ask the Supa Admin to reset it. Your normal administrator sign-in password is still required.</p>
  </div></section></main>;
}
