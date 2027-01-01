# CRYSTAL INVESTMENTS — PWA and administrator setup

## PWA installation
The site currently includes an installable Progressive Web App (PWA), with a web manifest, app icons, a service worker, an offline fallback and an install suggestion titled **Get Crystal Investment App**. A PWA can be added to a phone's home screen and opened in a standalone app-like window, but it is still web technology, not a native Android/iOS package.

- Deploy over HTTPS (Vercel provides HTTPS on deployed domains).
- Open the website in a supported browser.
- On supported Chromium browsers, use the **Install app** button when the browser makes the install prompt available.
- On iPhone/iPad Safari, use Share → Add to Home Screen.
- The offline page is informational only. Investor/admin pages and financial data are not cached for offline access.

The install suggestion is not a push-notification system. Web Push requires VAPID keys, a server-side subscription endpoint, a secure subscription store, and a trusted push sender. Do not add VAPID private keys to `NEXT_PUBLIC_*` variables or browser code.

## Supa Admin and Junior Admin
1. Sign in using the existing Supabase Auth account.
2. The public header calls `crystal_admin_access()`; an active administrator sees **Admin Panel**.
3. Supa Admin opens the administrator access module.
4. Appoint an existing registered user as Junior Admin. The new Junior Admin initially has no module permissions.
5. Select the Junior Admin and tick only the modules they need.
6. Save permissions. A verified, session-bound 8-digit administrator PIN is required; the database RPC validates the role, keys and values and writes an audit record.
7. Untick permissions and save to revoke them. The database permission function is checked on protected calls, so the UI is not the security boundary.
8. Supa Admin can promote, demote or remove administrator access. Database safeguards protect the last Supa Admin.

The Admin Console PIN is stored as a one-way hash, expires after 15 minutes, and is rate-limited. Supa Admin can reset an administrator PIN.

## Supabase migration safety
Do not execute the new migration until the actual project migration history and schema are reviewed. The repository contains a duplicate `202611110002` version prefix, and the legacy financial foundation has been reported as applied. Do not reset the project or delete existing data.

Never put a Supabase service-role key, database password, Daraja secret or VAPID private key in browser code, GitHub, or chat.

## Native mobile app
The PWA is not a native Android or iOS app. A native app requires a separate mobile project, app identifiers, platform-specific build and signing, and store distribution or a signed Android install package. Keep the website and native app connected to the same Supabase backend; do not duplicate financial rules or store credentials in the mobile client.
