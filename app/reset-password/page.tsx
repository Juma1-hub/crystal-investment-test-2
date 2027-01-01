"use client";
import Link from "next/link";
import {FormEvent,useCallback,useEffect,useState} from "react";
import {useRouter} from "next/navigation";
import {getSupabaseBrowserClient} from "@/lib/supabase";

type RecoveryFactor = { id: string; type: "totp" | "phone"; label: string; phone?: string };

export default function ResetPassword(){
 const router=useRouter();
 const [ready,setReady]=useState(false);
 const [mfaRequired,setMfaRequired]=useState(false);
 const [factors,setFactors]=useState<RecoveryFactor[]>([]);
 const [factorId,setFactorId]=useState("");
 const [challengeId,setChallengeId]=useState("");
 const [code,setCode]=useState("");
 const [password,setPassword]=useState("");
 const [confirm,setConfirm]=useState("");
 const [message,setMessage]=useState("");
 const [error,setError]=useState("");
 const [busy,setBusy]=useState(false);

 const assessRecoverySession=useCallback(async()=>{
  const db=getSupabaseBrowserClient();if(!db)return;
  const {data:aalData,error:aalError}=await db.auth.mfa.getAuthenticatorAssuranceLevel();
  if(aalError){setError("We couldn't check your account's security verification. Please reopen the recovery link.");return;}
  if(aalData.nextLevel==="aal2"&&aalData.currentLevel!=="aal2"){
   const {data:factorData,error:factorError}=await db.auth.mfa.listFactors();
   if(factorError){setError("We couldn't load your registered verification method. Please try again.");return;}
   const available:RecoveryFactor[]=[
    ...(factorData.totp||[]).filter(x=>x.status==="verified").map(x=>({id:x.id,type:"totp" as const,label:x.friendly_name||"Authenticator app"})),
    ...(factorData.phone||[]).filter(x=>x.status==="verified").map(x=>({id:x.id,type:"phone" as const,label:x.friendly_name||"Phone verification",phone:x.phone}))
   ];
   if(!available.length){setError("This account requires an additional security verification method, but no verified method is available. Contact support to recover account access.");return;}
   setFactors(available);setFactorId(available[0].id);setMfaRequired(true);setReady(false);setError("");return;
  }
  setMfaRequired(false);setReady(true);setError("");
 },[]);

 useEffect(()=>{
  const db=getSupabaseBrowserClient();
  if(!db){setError("The recovery link could not be verified. Please request a new link.");return;}
  let live=true;
  const assess=async()=>{if(live)await assessRecoverySession();};
  const {data:{subscription}}=db.auth.onAuthStateChange((event,session)=>{
   if((event==="PASSWORD_RECOVERY"||event==="SIGNED_IN")&&session)void assess();
  });
  const verify=async()=>{
   try{
    const url=new URL(window.location.href);
    const codeParam=url.searchParams.get("code");
    if(codeParam){const {error:exchangeError}=await db.auth.exchangeCodeForSession(codeParam);if(!exchangeError){await assess();return;}}
    const tokenHash=url.searchParams.get("token_hash");
    if(tokenHash&&url.searchParams.get("type")==="recovery"){const {error:verifyError}=await db.auth.verifyOtp({token_hash:tokenHash,type:"recovery"});if(!verifyError){await assess();return;}}
    const hash=new URLSearchParams(url.hash.replace(/^#/,""));
    const accessToken=hash.get("access_token"),refreshToken=hash.get("refresh_token");
    if(hash.get("type")==="recovery"&&accessToken&&refreshToken){const {error:setSessionError}=await db.auth.setSession({access_token:accessToken,refresh_token:refreshToken});if(!setSessionError){await assess();return;}}
    const {data:{session}}=await db.auth.getSession();
    if(session){await assess();return;}
    if(live)setError("This recovery link is invalid or has expired. Please request a new one.");
   }catch{if(live)setError("This recovery link could not be verified. Please request a new one.");}
  };
  void verify();
  return()=>{live=false;subscription.unsubscribe();};
 },[assessRecoverySession]);

 async function verifyMfa(e:FormEvent){
  e.preventDefault();setError("");
  if(!factorId){setError("Select your registered verification method.");return;}
  const db=getSupabaseBrowserClient();if(!db)return;
  setBusy(true);
  try{
   const factor=factors.find(x=>x.id===factorId);
   if(!factor)throw new Error("The selected verification method is unavailable.");
   let activeChallenge=challengeId;
   if(factor.type==="phone"&&!activeChallenge){
    const {data:challenge,error:challengeError}=await db.auth.mfa.challenge({factorId});
    if(challengeError)throw challengeError;
    setChallengeId(challenge.id);setError("A verification code has been sent to your registered phone. Enter it above and select Verify and continue.");
    return;
   }
   if(!/^\d{6,8}$/.test(code.trim())){setError("Enter the current verification code.");return;}
   if(!activeChallenge){
    const {data:challenge,error:challengeError}=await db.auth.mfa.challenge({factorId});
    if(challengeError)throw challengeError;
    activeChallenge=challenge.id;
   }
   const {error:verifyError}=await db.auth.mfa.verify({factorId,challengeId:activeChallenge,code:code.trim()});
   if(verifyError)throw verifyError;
   await assessRecoverySession();
   setCode("");setChallengeId("");
  }catch(err){
   setError(err instanceof Error?err.message:"We couldn't verify that code. Please try again.");
  }finally{setBusy(false);}
 }

 async function submit(e:FormEvent){
  e.preventDefault();setError("");setMessage("");
  if(password.length<10){setError("Use a password with at least 10 characters.");return;}
  if(password!==confirm){setError("The passwords do not match.");return;}
  const db=getSupabaseBrowserClient();if(!db){setError("The password could not be updated. Please try again.");return;}
  setBusy(true);
  const {data:aalData,error:aalError}=await db.auth.mfa.getAuthenticatorAssuranceLevel();
  if(aalError||aalData.currentLevel!=="aal2"&&aalData.nextLevel==="aal2"){
   setBusy(false);setMfaRequired(true);setReady(false);await assessRecoverySession();
   setError("Complete your account's additional security verification before changing the password.");return;
  }
  const {error:updateError}=await db.auth.updateUser({password});
  setBusy(false);
  if(updateError){
   if(updateError.code==="insufficient_aal"){setMfaRequired(true);setReady(false);await assessRecoverySession();}
   setError(updateError.message||"The password could not be updated. Please try again.");return;
  }
  setMessage("Your password has been updated. You can now sign in.");
  window.dispatchEvent(new Event("crystal-session-change"));
  window.setTimeout(()=>router.replace("/login"),1200);
 }

 const selectedFactor=factors.find(x=>x.id===factorId);
 return <section className="section section-soft"><div className="container"><div className="form-shell">
  <div className="eyebrow">Account security</div><h2>Create a new password.</h2>
  <p>Choose a new password for your CRYSTAL INVESTMENTS account.</p>
  {mfaRequired?<form className="form-grid" onSubmit={verifyMfa}>
   <p>Your account has an additional security check. Verify it before changing your password.</p>
   {factors.length>1&&<label>Verification method<select value={factorId} onChange={e=>{setFactorId(e.target.value);setChallengeId("");setCode("");}}>{factors.map(f=><option key={f.id} value={f.id}>{f.label}{f.phone?" ("+f.phone+")":""}</option>)}</select></label>}
   <label>{selectedFactor?.type==="phone"?"Code sent to your phone":"Authenticator app code"}<input type="text" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6,8}" maxLength={8} required={selectedFactor?.type!=="phone"||Boolean(challengeId)} value={code} onChange={e=>setCode(e.target.value.replace(/\D/g,""))} required/></label>
   <button className="button button-gold" type="submit" disabled={busy}>{busy?"Please wait…":selectedFactor?.type==="phone"&&!challengeId?"Send verification code":"Verify and continue"}</button>
   {selectedFactor?.type==="phone"&&!challengeId&&<p className="form-note">We will send a one-time code to your registered phone number.</p>}
  </form>:ready?<form className="form-grid" onSubmit={submit}>
   <label>New password<input type="password" autoComplete="new-password" minLength={10} value={password} onChange={e=>setPassword(e.target.value)} required/></label>
   <label>Confirm new password<input type="password" autoComplete="new-password" minLength={10} value={confirm} onChange={e=>setConfirm(e.target.value)} required/></label>
   <button className="button button-gold" type="submit" disabled={busy}>{busy?"Updating…":"Update password"}</button>
  </form>:<p className="form-note">{error||"Verifying your recovery link…"}</p>}
  {message&&<p className="success-message" role="status">{message}</p>}
  {error&&(ready||mfaRequired)&&<p className="form-note" role="alert">{error}</p>}
  <p className="form-note"><Link href="/forgot-password">Request another recovery link</Link></p>
 </div></div></section>;
}
