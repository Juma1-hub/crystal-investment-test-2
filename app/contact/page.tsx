"use client";
import {FormEvent,useEffect,useState} from "react";
import {getSupabaseBrowserClient} from "@/lib/supabase";
export default function Contact(){
 const [message,setMessage]=useState(""),[error,setError]=useState(""),[busy,setBusy]=useState(false);
 const [contact,setContact]=useState({headquarters:"",physicalAddress:"",supportEmail:"",supportPhone:""});
 useEffect(()=>{let active=true;const db=getSupabaseBrowserClient();if(!db)return;db.rpc("crystal_get_public_site_configuration").then(({data,error})=>{if(!active||error)return;const s=data?.platform_settings||{};setContact({headquarters:s.headquarters||"",physicalAddress:s.physicalAddress||"",supportEmail:s.supportEmail||"",supportPhone:s.supportPhone||""});});return()=>{active=false}},[]);
 async function submit(e:FormEvent<HTMLFormElement>){
  e.preventDefault();setMessage("");setError("");setBusy(true);
  const form=e.currentTarget;const data=new FormData(form);
  const name=String(data.get("name")||"").trim(),email=String(data.get("email")||"").trim(),category=String(data.get("type")||"General enquiry"),body=String(data.get("message")||"").trim();
  if(!name||!email||body.length<5){setError("Failed");setBusy(false);return;}
  const db=getSupabaseBrowserClient();if(!db){setError("Failed");setBusy(false);return;}
  const {error:submitError}=await db.rpc("public_submit_contact_enquiry",{p_name:name,p_email:email,p_category:category,p_subject:category,p_message:body,p_website:String(data.get("website")||"")});
  setBusy(false);
  if(submitError){setError("Failed");return;}
  setMessage("Success");form.reset();
 }
 return <><section className="page-hero"><div className="container"><div className="eyebrow">Contact us</div><h1>Let's start a conversation.</h1><p>Reach out for general enquiries, potential partnerships and investor relations.</p></div></section><section className="section section-soft"><div className="container"><div className="contact-details">{contact.headquarters&&<p><b>Headquarters</b><br/>{contact.headquarters}</p>}{contact.physicalAddress&&<p><b>Address</b><br/>{contact.physicalAddress}</p>}{contact.supportEmail&&<p><b>Support email</b><br/><a href={`mailto:${contact.supportEmail}`}>{contact.supportEmail}</a></p>}{contact.supportPhone&&<p><b>Support phone</b><br/><a href={`tel:${contact.supportPhone}`}>{contact.supportPhone}</a></p>}</div><div className="form-shell"><h2>Send an enquiry</h2><p>Complete the form to contact our team.</p><form className="form-grid" onSubmit={submit}><label>Full name<input name="name" maxLength={160} autoComplete="name" required/></label><label>Email address<input name="email" type="email" maxLength={254} autoComplete="email" required/></label><label>Enquiry type<select name="type" defaultValue="General enquiry"><option>General enquiry</option><option>Investor relations</option><option>Partnership</option><option>Other</option></select></label><label>Message<textarea name="message" maxLength={10000} required/></label><label aria-hidden="true" style={{position:"absolute",left:"-10000px",width:1,height:1,overflow:"hidden"}}>Website<input name="website" tabIndex={-1} autoComplete="off"/></label><button className="button button-gold" type="submit" disabled={busy}>{busy?"Sending…":"Send enquiry"}</button></form>{error&&<p className="form-note" role="alert">{error}</p>}{message&&<p className="form-note" role="status">{message}</p>}</div></div></section></>;
}
