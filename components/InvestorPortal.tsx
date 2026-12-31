"use client";
import Link from "next/link";
import {useEffect,useRef,useState} from "react";
import {useRouter,usePathname} from "next/navigation";
import {Home,Wallet,BriefcaseBusiness,ArrowDownToLine,ArrowUpFromLine,FileText,ShieldCheck,LogOut,UserRound,History,ChevronDown,Menu,X,MessageCircle,Bell} from "lucide-react";
import BrandMark from "./BrandMark";
import {getSupabaseBrowserClient} from "@/lib/supabase";
import InvestorInvestmentList from "./InvestorInvestmentList";
import {CurrencyValue} from "./CurrencyValue";
import InvestorReferralPanel from "./InvestorReferralPanel";
import InvestorKycUpload from "./InvestorKycUpload";
import InvestorStatement from "./InvestorStatement";
import InvestorSupportInbox from "./InvestorSupportInbox";
import InvestorNotificationSettings from "./InvestorNotificationSettings";
import {InvestorSupportUnreadBadge} from "./InvestorSupportInbox";

const links=[
 {label:"Overview",href:"/investor",icon:Home},
 {label:"My investments",href:"/investor/investments",icon:BriefcaseBusiness},
 {label:"Deposits",href:"/investor/deposits",icon:ArrowDownToLine,children:[{label:"Deposit records",href:"/investor/deposit-records"}]},
 {label:"Withdrawals",href:"/investor/withdrawals",icon:ArrowUpFromLine,children:[{label:"Withdrawal requests",href:"/investor/withdrawal-requests"}]},
 {label:"Statements & documents",href:"/investor/documents",icon:FileText},
 {label:"Profile & security",href:"/investor/profile",icon:ShieldCheck},
 {label:"Transactions",href:"/investor/transactions",icon:History},
 {label:"Referral programme",href:"/investor/referrals",icon:UserRound},
 {label:"Support inbox",href:"/investor/support",icon:MessageCircle},
 {label:"Notifications",href:"/investor/notifications",icon:Bell},
];
export function InvestorFrame({children}:{children:React.ReactNode}){
 const [name,setName]=useState("Investor"); const [mobileNavOpen,setMobileNavOpen]=useState(false); const [checkingAuth,setCheckingAuth]=useState(true); const router=useRouter(); const path=usePathname();
 useEffect(()=>{let active=true;const supabase=getSupabaseBrowserClient();if(!supabase){setCheckingAuth(false);router.replace("/login");return;}supabase.auth.getSession().then(async({data})=>{if(!active)return;if(!data.session){setCheckingAuth(false);router.replace("/login");return;}const {data:profile}=await supabase.from("investor_profiles").select("full_name,preferred_currency").eq("id",data.session.user.id).maybeSingle();if(!active)return;setName(profile?.full_name||String(data.session.user.user_metadata?.full_name||data.session.user.email||"Investor"));window.dispatchEvent(new CustomEvent("crystal-currency-change",{detail:"KES"}));setCheckingAuth(false);});const {data:{subscription}}=supabase.auth.onAuthStateChange((_event,session)=>{if(!session)router.replace("/login")});return()=>{active=false;subscription.unsubscribe()}},[router]);
 useEffect(()=>{setMobileNavOpen(false);window.scrollTo({top:0,behavior:"instant" as ScrollBehavior});},[path]);
 async function signOut(){const supabase=getSupabaseBrowserClient();if(supabase)await supabase.auth.signOut();window.dispatchEvent(new Event("crystal-session-change"));router.push("/");}
 if(checkingAuth)return <main className="investor-shell"><section className="investor-main"><div className="portal-card">Checking investor access…</div></section></main>;
 return <main className="investor-shell"><aside className={`investor-sidebar ${mobileNavOpen?"mobile-nav-open":""}`}><div className="investor-sidebar-head"><Link href="/" className="investor-brand"><BrandMark size={39}/><span><b>CRYSTAL</b><small>INVESTMENTS</small></span></Link><button className="investor-menu-toggle" type="button" aria-expanded={mobileNavOpen} aria-controls="investor-navigation" onClick={()=>setMobileNavOpen(v=>!v)}>{mobileNavOpen?<X size={18}/>:<Menu size={18}/>}<span>{mobileNavOpen?"Close":"Menu"}</span></button></div><Link href="/" className="portal-home" onClick={()=>setMobileNavOpen(false)}><Home size={16}/> Home</Link><div className="investor-label">INVESTOR ACCOUNT</div><nav id="investor-navigation" aria-label="Investor dashboard navigation"><Link href="/" className="mobile-home-link" onClick={()=>setMobileNavOpen(false)}><Home size={16}/><span>Home</span></Link>{links.map(({label,href,icon:Icon,children})=><div key={href}><Link href={href} prefetch={false} className={`dashboard-nav-link ${path===href?"active":""}`} aria-current={path===href?"page":undefined} onClick={()=>setMobileNavOpen(false)}><Icon size={17}/><span>{label}</span>{href==="/investor/support"&&<InvestorSupportUnreadBadge/>}</Link>{children?.map(child=><Link href={child.href} prefetch={false} key={child.href} className={`dashboard-nav-link subnav-link ${path===child.href?"active":""}`} aria-current={path===child.href?"page":undefined} onClick={()=>setMobileNavOpen(false)}><span>{child.label}</span></Link>)}</div>)}</nav><button className="sidebar-logout" onClick={signOut} type="button"><LogOut size={16}/> Log out</button></aside><section className="investor-main"><header className="investor-top"><div><div className="eyebrow">INVESTOR ACCOUNT</div><h1>{name}</h1></div><div className="currency-control"><label htmlFor="account-currency">Account currency</label><span id="account-currency" className="currency-fixed">KES</span><span className="avatar"><UserRound size={18}/></span></div></header>{children}</section></main>
}
export {CurrencyValue} from "./CurrencyValue";
export function InvestorSectionContent({section}:{section:string}){
 const [saved,setSaved]=useState(""); const [profile,setProfile]=useState({fullName:"",email:"",phone:"",country:""});
 useEffect(()=>{let active=true;const loadProfile=async()=>{const supabase=getSupabaseBrowserClient();if(!supabase)return;const {data:{user}}=await supabase.auth.getUser();if(!user||!active)return;const {data}=await supabase.from("investor_profiles").select("full_name,phone,country,preferred_currency").eq("id",user.id).maybeSingle();if(active)setProfile({fullName:data?.full_name||String(user.user_metadata?.full_name||""),email:user.email||"",phone:data?.phone||String(user.user_metadata?.phone||""),country:data?.country||String(user.user_metadata?.country||"")});};void loadProfile();return()=>{active=false}},[section]);
 const titles:Record<string,string>={investments:"My investments",deposits:"Deposits",withdrawals:"Withdrawals",documents:"Statements & documents",profile:"Profile & security",transactions:"Transactions",referrals:"Referral programme",support:"Support inbox",notifications:"Notifications","deposit-records":"Deposit records","withdrawal-requests":"Withdrawal requests"};
 const title=titles[section]||"Investor account";
 async function saveProfile(e:React.FormEvent){e.preventDefault();const supabase=getSupabaseBrowserClient();if(!supabase){setSaved("Your database connection is unavailable. Please sign in again.");return;}const {data:{user},error:authError}=await supabase.auth.getUser();if(authError||!user){setSaved("Your session has expired. Please sign in again.");return;}const {error}=await supabase.from("investor_profiles").update({full_name:profile.fullName,phone:profile.phone,country:profile.country,preferred_currency:"KES"}).eq("id",user.id);if(error){setSaved(`Profile could not be saved: ${error.message}`);return;}window.dispatchEvent(new CustomEvent("crystal-currency-change",{detail:"KES"}));setSaved("Profile saved.");}
 return <div className="portal-card section-card" id="investor-section-content" key={section}><div className="card-heading"><div><span className="eyebrow">ACCOUNT SERVICES</span><h2>{title}</h2></div></div>
 {section==="profile"?<form className="portal-form" onSubmit={saveProfile}><label>Full name<input value={profile.fullName||""} onChange={e=>setProfile({...profile,fullName:e.target.value})}/></label><label>Email address<input type="email" value={profile.email||""} readOnly/></label><label>Phone number<input value={profile.phone||""} onChange={e=>setProfile({...profile,phone:e.target.value})}/></label><label>Country<input value={profile.country||""} onChange={e=>setProfile({...profile,country:e.target.value})}/></label><label>Account currency<input value="KES" readOnly/></label><button className="button button-gold" type="submit">Save profile</button></form>
 :section==="deposits"||section==="deposit-records"?<DepositRequestForm/>
 :section==="withdrawals"||section==="withdrawal-requests"?<WithdrawalRequestForm/>
 :section==="investments"?<InvestorInvestmentList/>
 :section==="referrals"?<InvestorReferralPanel/>
 :section==="transactions"?<InvestorTransactions/>
 :section==="documents"?<><InvestorKycUpload/><InvestorStatement/></>
 :section==="support"?<InvestorSupportInbox/>
 :section==="notifications"?<InvestorNotificationSettings/>
 :<div className="portal-empty">No transactions have been recorded in this account.</div>}
 {saved&&<p className="action-result" role="status">{saved}</p>}</div>
}

function DepositRequestForm(){
 const [amount,setAmount]=useState(""),[method,setMethod]=useState("M-Pesa manual reference"),[sender,setSender]=useState(""),[reference,setReference]=useState(""),[rows,setRows]=useState<any[]>([]),[note,setNote]=useState(""),[promptSent,setPromptSent]=useState(false),[busy,setBusy]=useState(false);
 const currency="KES"; const db=getSupabaseBrowserClient(); const requestId=useRef<string|null>(null);
 useEffect(()=>{let live=true;async function load(){if(!db)return;const {data}=await db.from("deposit_requests").select("id,amount,currency,payment_method,payment_reference,status,provider_status,provider_receipt,created_at").order("created_at",{ascending:false});if(live)setRows(data||[])}void load();return()=>{live=false}},[]);
 async function submit(e:React.FormEvent){e.preventDefault();if(!db){setNote("Your database connection is unavailable. Please sign in again.");return;}const numericAmount=Number(amount);if(!Number.isFinite(numericAmount)||numericAmount<=0||Math.round(numericAmount*100)!==numericAmount*100){setNote("Enter a positive amount with no more than two decimal places.");setPromptSent(false);return;}if(method==="M-Pesa prompt request"){setNote("M-Pesa STK Push will be integrated in a later phase. No payment was initiated. Choose manual M-Pesa reference or bank transfer.");setPromptSent(false);return;}setBusy(true);if(!requestId.current)requestId.current=crypto.randomUUID();const clientRequestId=requestId.current;let errorMessage="";let successMessage="";if(method==="M-Pesa prompt request"){const {data,error}=await db.functions.invoke("mpesa-stk-push",{body:{amount:numericAmount,phone:sender,clientRequestId}});if(error){errorMessage="M-Pesa STK Push is not enabled yet. No payment was initiated. Choose manual M-Pesa reference or bank transfer.";}else if(!data?.ok)errorMessage=String(data?.error||"M-Pesa STK Push is not enabled yet. No payment was initiated.");else successMessage="M-Pesa prompt sent.";}else{const {error}=await db.rpc("investor_submit_deposit",{p_amount:numericAmount,p_currency:currency,p_method:method,p_reference:reference,p_sender_name:sender,p_client_request_id:clientRequestId});if(error)errorMessage=`Deposit request could not be submitted: ${error.message}`;else successMessage="Deposit request submitted for review. It will only be credited after verification and approval.";}setBusy(false);if(errorMessage){setNote(errorMessage);setPromptSent(false);return;}requestId.current=null;setNote(successMessage);setPromptSent(method==="M-Pesa prompt request");setAmount("");setReference("");setSender("");const {data}=await db.from("deposit_requests").select("id,amount,currency,payment_method,payment_reference,status,provider_status,provider_receipt,created_at").order("created_at",{ascending:false});setRows(data||[]);}
 return <><form className="portal-form" onSubmit={submit}><label>Deposit amount<input type="number" min="0.01" step="0.01" value={amount} onChange={e=>{requestId.current=null;setAmount(e.target.value)}} required/></label><label>Currency<input value="KES" readOnly/></label><label>Payment method<select value={method} onChange={e=>{requestId.current=null;setMethod(e.target.value)}}><option value="M-Pesa prompt request" disabled>M-Pesa STK Push (coming later)</option><option>M-Pesa manual reference</option><option>Bank transfer</option></select></label><label>{method.startsWith("M-Pesa")?"M-Pesa phone number":"Account / sender name"}<input value={sender} onChange={e=>{requestId.current=null;setSender(e.target.value)}} maxLength={160} required/></label><label>{method==="M-Pesa prompt request"?"Payment reference (if already paid)":method==="M-Pesa manual reference"?"M-Pesa transaction reference":"Payment reference / transaction code"}<input value={reference} onChange={e=>{requestId.current=null;setReference(e.target.value)}} maxLength={160} required={method!=="M-Pesa prompt request"}/></label><button className="button button-gold" disabled={busy}>{busy?"Submitting…":method==="M-Pesa prompt request"?"Request M-Pesa prompt":method==="M-Pesa manual reference"?"Submit M-Pesa reference":"Submit bank deposit details"}</button></form>{note&&<p className={`action-result ${note.startsWith("Deposit request submitted") ? "success" : "failed"}`} role="status">{note}</p>}{promptSent&&<p className="admin-help">Please enter your M-Pesa PIN on the prompt sent to your phone.</p>}<RequestHistory rows={rows}/></>;
}
function WithdrawalRequestForm(){
 const [rows,setRows]=useState<any[]>([]),[available,setAvailable]=useState<number|null>(null),[amount,setAmount]=useState(""),[method,setMethod]=useState("M-Pesa"),[holder,setHolder]=useState(""),[account,setAccount]=useState(""),[bank,setBank]=useState(""),[notice,setNotice]=useState(""),[busy,setBusy]=useState(false);
 const db=getSupabaseBrowserClient();const requestId=useRef<string|null>(null);
 async function load(){if(!db)return;const [requests,balances]=await Promise.all([db.from("withdrawal_requests").select("id,amount,currency,destination_details,status,created_at").order("created_at",{ascending:false}),db.rpc("investor_get_account_balances_v2")]);setRows(requests.data||[]);if(!balances.error){const kes=(balances.data||[]).find((r:any)=>r.currency==="KES");setAvailable(Number(kes?.available_balance||0));}else{setAvailable(null);}}
 useEffect(()=>{void load()},[]);
 async function submit(e:React.FormEvent){e.preventDefault();if(!db){setNotice("Your database connection is unavailable. Please sign in again.");return;}setBusy(true);setNotice("");if(!requestId.current)requestId.current=crypto.randomUUID();const destination={method,account_holder:holder.trim(),account_number:account.trim(),bank_name:method==="Bank transfer"?bank.trim():"",request_id:requestId.current};const {error}=await db.rpc("investor_submit_withdrawal_v2",{p_amount:Number(amount),p_currency:"KES",p_destination:destination});setBusy(false);if(error){setNotice(`Withdrawal request could not be submitted: ${error.message}`);return;}requestId.current=null;setNotice("Your withdrawal request is being processed.");setAmount("");setHolder("");setAccount("");setBank("");await load();}
 return <><div className="admin-help" role="note">Your withdrawal request is processed subject to available balance and approval. The requested amount is reserved while pending. Rejected or cancelled requests release the reservation. The ledger is debited only after independently verified payout.</div>{available!==null&&<p className="admin-help">Available to request: <b>KES {available.toLocaleString(undefined,{minimumFractionDigits:2,maximumFractionDigits:2})}</b></p>}<form className="portal-form" onSubmit={submit}><label>Withdrawal amount (KES)<input type="number" min="0.01" step="0.01" value={amount} onChange={e=>setAmount(e.target.value)} required/></label><label>Payment method<select value={method} onChange={e=>setMethod(e.target.value)}><option>M-Pesa</option><option>Bank transfer</option></select></label><label>Account holder<input value={holder} onChange={e=>setHolder(e.target.value)} maxLength={160} required/></label><label>{method==="M-Pesa"?"M-Pesa phone number":"Bank account number"}<input value={account} onChange={e=>setAccount(e.target.value)} maxLength={100} required/></label>{method==="Bank transfer"&&<label>Bank name<input value={bank} onChange={e=>setBank(e.target.value)} maxLength={160} required/></label>}<button className="button button-gold" type="submit" disabled={busy||available===null}>{busy?"Submitting…":available===null?"Withdrawal service unavailable":"Submit withdrawal request"}</button></form>{notice&&<p className={`action-result ${notice === "Your withdrawal request is being processed." ? "success" : "failed"}`} role="status">{notice}</p>}<RequestHistory rows={rows}/></>;
}
function InvestorTransactions(){
  const [rows,setRows]=useState<any[]>([]);const [loading,setLoading]=useState(true);const [error,setError]=useState("");
  useEffect(()=>{
    let live=true;
    const db=getSupabaseBrowserClient();
    const load=async()=>{
      if(!db){setError("The transaction service is unavailable. Please sign in again.");setLoading(false);return;}
      const [d,w]=await Promise.all([
        db.from("deposit_requests").select("id,amount,currency,payment_method,payment_reference,status,provider_status,provider_receipt,created_at").order("created_at",{ascending:false}),
        db.from("withdrawal_requests").select("id,amount,currency,destination_details,status,created_at").order("created_at",{ascending:false})
      ]);
      if(!live)return;
      if(d.error||w.error){setError(`Transaction history could not be loaded: ${d.error?.message||w.error?.message}`);setRows([]);}
      else{
        const combined=[...(d.data||[]).map((r:any)=>({...r,kind:"Deposit",detail:r.payment_method||r.payment_reference||"Deposit"})),...(w.data||[]).map((r:any)=>({...r,kind:"Withdrawal",detail:r.destination_details?.method||"Withdrawal"}))].sort((a,b)=>new Date(b.created_at).getTime()-new Date(a.created_at).getTime());
        setRows(combined);setError("");
      }
      setLoading(false);
    };
    void load();
    const refresh=()=>{void load();};
    const channel=db?.channel("crystal-investor-transactions")
      .on("postgres_changes",{event:"*",schema:"public",table:"deposit_requests"},refresh)
      .on("postgres_changes",{event:"*",schema:"public",table:"withdrawal_requests"},refresh)
      .subscribe();
    const timer=window.setInterval(refresh,30000);
    return()=>{live=false;window.clearInterval(timer);if(db&&channel)void db.removeChannel(channel);};
  },[]);
  return <div className="record-list"><h3>Transaction history</h3>{loading?<p className="portal-empty">Loading transactions…</p>:error?<p className="portal-empty" role="status">{error}</p>:rows.length===0?<p className="portal-empty">No transactions have been recorded.</p>:rows.map(r=><div className="record-row" key={`${r.kind}-${r.id}`}><span><b>{r.kind} · <CurrencyValue amount={Number(r.amount)} sourceCurrency={r.currency}/></b><small>{r.detail} · {new Date(r.created_at).toLocaleString()}</small></span><em>{r.status}</em></div>)}</div>
 }
function RequestHistory({rows}:{rows:any[]}){return <div className="record-list"><h3>Request history</h3>{!rows.length?<p className="portal-empty">No requests yet.</p>:rows.map(r=><div className="record-row" key={r.id}><span><b><CurrencyValue amount={Number(r.amount)} sourceCurrency={r.currency}/></b><small>{r.payment_reference||r.provider_receipt||r.destination_details?.account_number||r.payment_method||"Request"}{r.provider_status?` · Provider: ${r.provider_status}`:""} · {new Date(r.created_at).toLocaleDateString()}</small></span><em>{r.status}</em></div>)}</div>}

function RecordList({records}:{records:any[]}){return <div className="record-list"><h3>Recent records</h3>{records.length===0?<p className="portal-empty">No records yet.</p>:records.map((r:any)=><div className="record-row" key={r.id}><span><b><CurrencyValue amount={Number(r.amount||0)} sourceCurrency={r.currency||"KES"}/></b><small>{r.reference||r.destination||"Request"} · {r.date}</small></span><em>{r.status}</em></div>)}</div>}
