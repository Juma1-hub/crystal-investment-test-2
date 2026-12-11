# CRYSTAL INVESTMENTS — Frontend Handoff

## Included
- December 9 testing repository as the source baseline.
- December 10 investor support unread-count polling repair retained.
- Modern corporate styling with distinct investor and administrator workspaces.
- Updated investor income period cards, support inbox, referral programme, deposit/withdrawal flows and profile actions.
- Expanded administrator investor list with search, sorting and pagination.
- Expanded platform snapshot and analytics period filters.
- Security warning centre with acknowledge/investigate/resolve controls.
- Notification composer with all/selected/individual/group audiences and delivery history.
- Configurable headquarters, physical address, investor-relations/support emails and phone numbers on admin settings, footer and contact page.
- Audit report filters, actor identity columns and CSV export; Clear View is local UI state only.
- Processing controls expose independent automatic/manual switches.
- System health includes provider, Edge Function and scheduled-job status fields.
- Supabase frontend contract and 24-requirement implementation map.

## Environment
Copy `.env.example` to `.env.local` and populate only with the TEST Supabase project's public URL and publishable key. Never put a service-role key in browser environment variables or commit secrets.

## Verification performed
- TypeScript/TSX transpile syntax: 112 files, zero syntax diagnostics.
- Project rules: 60/60 passed.
- Cloudflare rate-limit/gateway tests: 5/5 passed.
- ZIP integrity: verified after packaging.
- Production database: not accessed or modified.

## Not verified
Dependency installation timed out and the package registry was unavailable during this run. Therefore `npm run build` and full semantic TypeScript checking could not be completed. A browser end-to-end run against the TEST Supabase project is also pending.

## Backend dependencies
The UI is wired to documented Supabase RPC/table/Edge Function contracts. Missing RPCs and tables must be implemented on the separate TEST Supabase project before those workflows can return live data. No backend migration or database write is included in this frontend package.
