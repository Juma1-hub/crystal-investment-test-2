import type { Metadata, Viewport } from "next";
import "./globals.css";
import SiteChrome from "@/components/SiteChrome";
import PWAInstaller from "@/components/PWAInstaller";
import SiteTrafficTracker from "@/components/SiteTrafficTracker";

export const metadata: Metadata = {
  title: "Crystal Investments | Investing Today. Building Tomorrow.",
  description: "Explore the investment philosophy, divisions and opportunities of Crystal Investments.",
  applicationName: "CRYSTAL INVESTMENTS",
  manifest: "/manifest.webmanifest",
  appleWebApp: { capable: true, statusBarStyle: "default", title: "CRYSTAL" },
  icons: {
    icon: [{ url: "/icons/crystal-192.png", sizes: "192x192", type: "image/png" }],
    apple: [{ url: "/icons/crystal-192.png", sizes: "192x192", type: "image/png" }]
  }
};
export const viewport: Viewport = { themeColor: "#174b3b", width: "device-width", initialScale: 1 };
export default function RootLayout({ children }: { children: React.ReactNode }) {
  return <html lang="en"><body><a className="skip-link" href="#main-content">Skip to content</a><SiteChrome><div id="main-content" tabIndex={-1}>{children}</div></SiteChrome><PWAInstaller/><SiteTrafficTracker/></body></html>;
}
