"use client";
import Link from "next/link";
import {useEffect,useState} from "react";
import {getSupabaseBrowserClient} from "@/lib/supabase";
type Division={id:string;title:string;division:string;summary:string};
const fallback: Division[] = [
 {id:"energy",title:"Energy & Petroleum",division:"Energy & Petroleum",summary:"Energy infrastructure, petroleum value chains and related operating opportunities."},
 {id:"agriculture",title:"Agriculture & Agribusiness",division:"Agriculture & Agribusiness",summary:"Agricultural production, processing, storage and supply-chain opportunities."},
 {id:"real-estate",title:"Real Estate",division:"Real Estate",summary:"Property, development and income-generating real-asset opportunities."},
 {id:"mining",title:"Mining",division:"Mining",summary:"Responsible mineral development, processing and supporting infrastructure."},
 {id:"shipping",title:"Shipping",division:"Shipping",summary:"Maritime transport, logistics, ports and shipping-related services."},
 {id:"technology",title:"Technology",division:"Technology",summary:"Technology businesses, digital infrastructure and innovation-led opportunities."},
 {id:"global-markets",title:"Global Markets",division:"Global Markets",summary:"Eligible global-market opportunities subject to applicable mandates and controls."},
 {id:"general-investments",title:"General Investments",division:"General Investments",summary:"Diversified opportunities that complement the platform’s investment strategy."}
];
export default function HomeDivisionGrid(){
 const [rows,setRows]=useState<Division[]>([]);
 useEffect(()=>{let live=true;const db=getSupabaseBrowserClient();if(!db)return;void db.rpc("public_get_investment_divisions").then(({data,error})=>{if(live)setRows(!error&&Array.isArray(data)&&data.length ? data as Division[] : fallback)});return()=>{live=false}},[]);
 return <div className="cards">{(rows.length?rows:fallback).map((d,i)=><Link className={`card sector-card sector-card-${i+1}`} href="/divisions" key={d.id}><span className="card-number">0{i+1}</span><h3>{d.title}</h3><p>{d.summary}</p></Link>)}</div>;
}
