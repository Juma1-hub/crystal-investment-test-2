"use client";
import Link from "next/link";
import {useEffect,useState} from "react";
import {getSupabaseBrowserClient} from "@/lib/supabase";
type Division={id:string;title:string;division:string;summary:string};
const fallback:Division[]=[
 {id:"energy",title:"Energy & Petroleum",division:"Energy & Petroleum",summary:"Energy infrastructure, petroleum value chains and related operating opportunities."},
 {id:"agriculture",title:"Agriculture & Agribusiness",division:"Agriculture & Agribusiness",summary:"Agricultural production, processing, storage and agribusiness value chains."},
 {id:"real-estate",title:"Real Estate",division:"Real Estate",summary:"Selected property, development and income-generating real asset opportunities."},
 {id:"mining",title:"Mining",division:"Mining",summary:"Responsible mineral resources, extraction services and supporting infrastructure."},
 {id:"shipping",title:"Shipping",division:"Shipping",summary:"Maritime logistics, shipping services, ports and related supply-chain assets."},
 {id:"technology",title:"Technology",division:"Technology",summary:"Technology platforms, digital services and innovation-led businesses."},
 {id:"global-markets",title:"Global Markets",division:"Global Markets",summary:"Eligible global market opportunities subject to risk review and applicable approvals."},
 {id:"general-investments",title:"General Investments",division:"General Investments",summary:"Diversified opportunities across selected sectors and investment structures."},
];
export default function HomeDivisionGrid(){
 const [rows,setRows]=useState<Division[]>(fallback);
 useEffect(()=>{let live=true;const db=getSupabaseBrowserClient();if(!db)return;void db.rpc("crystal_get_public_investment_divisions").then(({data,error})=>{if(!live||error||!Array.isArray(data)||!data.length)return;const aliases:[string,string[]][]=[["Energy & Petroleum",["Energy & Petroleum"]],["Agriculture & Agribusiness",["Agriculture & Agribusiness"]],["Real Estate",["Real Estate","Real Estate & Infrastructure"]],["Mining",["Mining","Mining & Minerals"]],["Shipping",["Shipping","Shipping & Logistics"]],["Technology",["Technology","Technology & Innovation"]],["Global Markets",["Global Markets","Global Markets & Securities"]],["General Investments",["General Investments","General Investments & Acquisitions"]]];const indexed=new Map((data as any[]).map(row=>[row.division,row]));const normalized=aliases.map(([label,names])=>{const row=names.map(name=>indexed.get(name)).find(Boolean);return row?{id:row.id,title:label,division:label,summary:row.summary||row.description||"Explore this investment division.",}:null}).filter(Boolean) as Division[];if(normalized.length===8)setRows(normalized)});return()=>{live=false}},[]);
 return <div className="cards">{rows.map((d,i)=><Link className={`card sector-card sector-card-${i+1}`} href="/divisions" key={d.id}><h3>{d.title}</h3><p>{d.summary}</p></Link>)}</div>;
}
