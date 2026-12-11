"use client";

import { usePathname } from "next/navigation";
import SiteHeader from "./SiteHeader";
import SiteFooter from "./SiteFooter";

/** Keep authenticated workspaces visually independent from the public website shell. */
export default function SiteChrome({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const isWorkspace = pathname === "/admin" || pathname.startsWith("/admin/") || pathname === "/investor" || pathname.startsWith("/investor/");

  if (isWorkspace) return <>{children}</>;
  return <>
    <SiteHeader />
    {children}
    <SiteFooter />
  </>;
}
