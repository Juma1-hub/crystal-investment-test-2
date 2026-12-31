"use client";
import {useCallback,useEffect,useState} from "react";
import {getSupabaseBrowserClient} from "@/lib/supabase";
import {CurrencyValue} from "./CurrencyValue";

export default function InvestorInvestmentList(){
 const [rows,setRows]=useState<any[]>([]);
 const [loading,setLoading]=useState(true);
 const [error,setError]=useState("");
 const load=useCallback(async()=>{
  const db=getSupabaseBrowserClient();
  if(!db){setError("The investment service is unavailable. Please sign in again.");setLoading(false);return;}
  const {data,error:queryError}=await db.from("investment_allocations")
   .select("id,project_name,amount,currency,status,terms_reference,activated_at,created_at")
   .order("created_at",{ascending:false});
  if(queryError){setError(`Investment records could not be loaded: ${queryError.message}`);setRows([]);}
  else{setRows(data||[]);setError("");}
  setLoading(false);
 },[]);
 useEffect(()=>{
  const db=getSupabaseBrowserClient();
  void load();
  if(!db)return;
  let active=true;
  const refresh=()=>{if(active)void load();};
  const channel=db.channel("crystal-investor-allocations")
   .on("postgres_changes",{event:"*",schema:"public",table:"investment_allocations"},refresh)
   .subscribe();
  const timer=window.setInterval(refresh,30000);
  return()=>{active=false;window.clearInterval(timer);void db.removeChannel(channel);};
 },[load]);
 if(loading)return <div className="portal-empty">Loading your investment records…</div>;
 if(error)return <div className="portal-empty" role="status">{error} <button type="button" className="admin-secondary" onClick={()=>{setLoading(true);void load();}}>Retry</button></div>;
 return rows.length?<div className="record-list">{rows.map(r=><article className="record-row" key={r.id}><span><b>{r.project_name}</b><small>{r.status} · {r.terms_reference}</small></span><strong><CurrencyValue amount={Number(r.amount)} sourceCurrency={r.currency}/></strong></article>)}</div>:<div className="portal-empty">No investment allocations have been recorded.</div>;
}
