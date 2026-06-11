# Full‑System QA Validation Report — Assan Jewel / Gold System POS

**Date:** 2026‑06‑11
**Performed by:** QA / Full‑Stack / DevOps / DBA validation pass
**Method:** Clean‑state rebuild + live execution. Backend run locally; every claim backed by an actual request, query, or test run — not code inspection alone.
**Scope:** `gold_backend` (Express 5 + MariaDB) and `gold_system` (Flutter desktop offline‑first + mobile online‑only). Blogs seeding (`seed_blogs.js`) untouched per instruction. Remote production DB never touched.

---

## 1. Executive summary

The system was rebuilt from a clean database, seeded with 3 plan tiers + test accounts, and exercised end‑to‑end: **130+ live API assertions, 27 Flutter tests (incl. a live sync round‑trip), and real integration‑test launches on macOS desktop and the iPhone 16e simulator.**

**Headline:** the codebase has been **heavily remediated since the 2026‑06‑09 audit** (which found 56 issues incl. 14 Critical). **All 14 Critical and the large majority of High findings are now verified FIXED at runtime.** The remaining issues are mostly new/minor (data‑integrity edge cases, a mobile plan‑fetch regression, an unenforced mobile‑app gate, and repo‑hygiene around stale migrations).

| Metric | Count |
|---|---|
| Total checks executed (API + DB + Flutter) | **~150** |
| Passed | **~141** |
| Failed (real bugs) | **7** |
| Test‑harness false‑negatives (reclassified pass) | 4 |
| Critical issues found (new) | **0** |
| Prior‑audit Critical findings re‑verified as FIXED | **14 / 14** |

**Production‑readiness:** The server‑side security & financial posture is now **strong**. The blocking items from the prior audit are resolved. Before shipping, address the **Medium** items below (item duplicate‑barcode overwrite, partial‑update field nulling, `getMySubscription` status filter, mobile `/subscriptions/plans` 401) and decide on mobile‑app gate enforcement.

---

## 2. Environment — what was reset & recreated

**Reset (clean state):**
- Discovered a **safety‑critical** layout: the shared XAMPP MySQL on `:3306` hosts **15+ unrelated client databases** (asaan, niazi_crm, traveloup, pos_db, sastybed, …). To avoid any risk to those, all destructive work was done in the **isolated MariaDB instance at `/tmp/goldmysql` on `:3307`** (contains only `gold_db`) — exactly as planned.
- Started the isolated MariaDB 10.4.28 on `:3307` (socket `/tmp/goldmysql/mysql.sock`).
- `DROP DATABASE gold_db` (was 26 tables) → recreated empty.
- Deleted 3 local Flutter SQLite DBs from the macOS app container (`~/Library/Containers/com.example.goldSystem/.../jewellery.db`, `jewellery_dev.db` ×2).
- **Production `.env` left untouched** — the backend & seeders were run with command‑line env overrides (`DB_PORT=3307 DB_NAME=gold_db DB_USER=root`), so the real secrets were never modified (`dotenv` does not override pre‑set vars).

**Recreated:**
- Applied **`scripts/schema.sql`** (the canonical post‑audit schema: 26 tables, 41 FKs, `DECIMAL` money, unique keys).
- New seeder **`scripts/seed_qa.js`** (idempotent): adds a `hasMobileApp` column, seeds 3 plan tiers, super‑admin, 3 owner accounts (one per tier) + active subscriptions + baseline settings/gold‑rate, and 1 staff sub‑user with partial RBAC permissions.

> **Note on migrations:** the legacy `scripts/migrations/*` are now **inconsistent with `schema.sql`** (see BUG‑08). The correct clean‑setup flow is **`schema.sql` alone**, which `seedDatabase.js` itself documents ("after scripts/schema.sql"). The CLAUDE.md instruction to "apply migrations" is stale.

---

## 3. Database — schema & seeders

- **Tables:** 26 — `users, plans, subscriptions, permissions, categories, customers, suppliers, karigars, gold_rates, jewellery_items, jewellery_images, sales, sale_items, payments, old_gold_purchases, exchanges, repairs, custom_orders, karigar_work, expenses, installment_plans, installment_payments, inventory_logs, settings, app_releases, blogs`.
- **Foreign keys:** 41 (all tenant tables → `users.id`; child tables → parents). Verified `ON DELETE CASCADE` works and orphan inserts are rejected (`ERROR 1452`).
- **Unique keys:** `uq_sales_owner_invoice(ownerId,invoiceNumber)`, `uq_users_email`, `uq_users_username`, `uq_items_owner_barcode`, `uq_items_owner_tag`, per‑table `(ownerId,uuid)`, `uq_permissions_user_module`.
- **Money/weight columns:** `DECIMAL(14,2)` / `DECIMAL(…,3)`.

**Seeders created:** `scripts/seed_qa.js` (this validation). `scripts/seedDatabase.js` left intact as reference. `scripts/seed_blogs.js` untouched.

---

## 4. Backend — services & infrastructure

| Area | Result |
|---|---|
| Boot (`node index.js`) | ✅ starts, `✅ Database connected`, port 3000 |
| `GET /api/v1/health` | ✅ `{status:OK, database:Connected, timezone:Asia/Karachi, version:1.3.0}` |
| Env validation (`config/env.js`) | ✅ fail‑fast on weak/short `JWT_SECRET`; old weak secret blocklisted; current secret 96 chars |
| Helmet security headers | ✅ HSTS, `X‑Content‑Type‑Options`, `X‑Frame‑Options`, COOP/CORP, Referrer‑Policy |
| Rate limiting | ✅ global `600/15min`, auth `20/15min` |
| CORS | ✅ restricted (`Vary: Origin`, no `ACAO:*`) |
| Queue workers / cron | ⚪ none exist (by design — stateless HTTP) |
| File storage | ✅ `/uploads` served with nosniff; item‑image/logo/release uploaders present |
| Logging | ⚪ console‑based (no structured logger) |

---

## 5. Accounts created (credentials)

| # | Tier | Email | Password | Mobile | Sync | Duration |
|---|------|-------|----------|--------|------|----------|
| — | super‑admin | `admin@assan-jewel.local` | `admin123` | — | — | must‑reset on first login |
| 1 | **Basic** (lowest) | `qa.basic@test.local` | `Test@1234` | ❌ | ❌ | 30 d |
| 2 | **Pro** (middle) | `qa.pro@test.local` | `Test@1234` | ✅ | ✅ | 30 d |
| 3 | **Enterprise** (highest) | `qa.enterprise@test.local` | `Test@1234` | ✅ | ✅ | 365 d |
| sub | staff under Enterprise | `qa.staff@test.local` | `Test@1234` | inherits | inherits | Customers RW, Inventory read‑only |

Plans seeded: **Basic** PKR 499 / 30d / no‑sync / no‑mobile / default; **Pro** PKR 990 / 30d / sync+mobile; **Enterprise** PKR 9,999 / 365d / sync+mobile.

---

## 6. API endpoint coverage (every endpoint exercised)

All route groups tested live (success + negative paths). Representative results:

**Auth:** register (✅ + forces role=owner/parentId=null), login (✅ + 401 bad creds + 400 missing field + generic dup msg), admin login/session/logout (✅). 
**Tenant CRUD** (full Create→List→GetById→Update→Delete on Enterprise owner): categories, customers, karigars, gold‑rates*, expenses, repairs, items, custom‑orders, exchanges, old‑gold, inventory‑logs — **all ✅**. (*gold‑rates has no GET‑by‑id/DELETE by design.) 
**Sales:** create/get/delete ✅ with server‑side recompute + stock guard. 
**Subscriptions:** `/me`, `/status`, `/history`, `/upgrade` (→Pending), `/renew`, public `/plans` (see BUG‑04). 
**Users:** owner create/list/permissions/update/delete full lifecycle ✅; staff blocked (✅ 403). 
**Settings:** GET + POST(save) + logo endpoints ✅. 
**Sync:** `/full`, `/pull`, `/changes` ✅ (gating below). 
**Admin/system:** `system-plans` CRUD, `system-subscriptions` (approve/reject), `system-owners` (status), `system-stats`, `system-profile` (update/password), `system-releases`, admin `blogs` CRUD — **all ✅** with `requireSuperAdmin` enforced (non‑admin → 403). 
**Public:** `/public/plans` ✅, `/public/blogs/latest` ✅, `/releases/latest` ✅, `/sitemap.xml` ✅, `/blogs` (HTML) ✅, `/health` ✅.

Harness artifacts: `gold_backend/scripts/qa/api_smoke.mjs` (+ `results-latest.json`), `gold_backend/scripts/qa/api_extra.mjs`.

---

## 7. CRUD coverage matrix

| Entity | Create | Read (list/byId) | Update | Delete (soft) | Notes |
|---|---|---|---|---|---|
| Categories | ✅ | ✅ | ✅ | ✅ | |
| Customers | ✅ | ✅ | ✅ | ✅ | creditBalance not client‑settable (FIN‑04) |
| Karigars | ✅ | ✅ | ✅ | ✅ | |
| Inventory items | ✅ | ✅ | ⚠️ | ✅ | BUG‑01 (dup barcode overwrite), BUG‑02 (update nulls omitted fields) |
| Gold rates | ✅ | list only | ✅ | n/a | no by‑id / delete by design |
| Expenses | ✅ | ✅ | ✅ | ✅ | negative amount → 400 |
| Repairs | ✅ | ✅ | ✅ | ✅ | mobile load error observed (BUG‑06) |
| Custom orders | ✅ | ✅ | ✅ | ✅ | |
| Exchanges | ✅ | ✅ | ✅ | ✅ | balance recomputed server‑side |
| Old‑gold | ✅ | ✅ | ✅ | ✅ | weights recomputed server‑side |
| Sales | ✅ | ✅ | n/a | ✅ (reverses stock+credit) | recompute + stock guard + idempotency |
| Inventory logs | ✅ | ✅ | — | — | |
| Users (sub‑users) | ✅ | ✅ | ✅ | ✅ (soft) | owner‑only |
| Settings | ✅ (upsert) | ✅ | ✅ | — | |
| Subscriptions | ✅ (request) | ✅ | admin‑approved | — | no self‑activation |
| Plans (admin) | ✅ | ✅ | ✅ | ✅ (blocked if in use) | |
| Blogs (admin) | ✅ | ✅ | ✅ | ✅ | seed content untouched |

---

## 8. Plan validation (3 tiers)

| Check | Basic | Pro | Enterprise |
|---|---|---|---|
| Login | ✅ | ✅ | ✅ |
| `/subscriptions/me` shows correct plan | ✅ | ✅ | ⚠️ BUG‑03 (showed Rejected‑Basic after an upgrade test) |
| `hasOnlineBackup` | 0 | 1 | 1 |
| Sync allowed (server) | ❌ 403 | ✅ 200 | ✅ 200 |
| Write gating (active sub) | ✅ allowed | ✅ | ✅ |
| Quota (`maxItems`) enforced | ✅ (403 over limit) | unlimited | unlimited |
| Upgrade → Pending (no self‑activate) | ✅ | ✅ | ✅ |
| Admin approve/reject | ✅ | ✅ | ✅ |
| Enterprise 365‑day duration | — | — | ✅ endDate +365d |
| **Mobile‑app gate** | ⚠️ **not enforced** (BUG‑05) | ✅ | ✅ |

- **Expired subscription → writes blocked (402), reads allowed** ✅ (verified by expiring a throwaway owner via SQL).
- **No self‑activation:** upgrade/renew always insert `Pending`; only `requireSuperAdmin` can approve ✅.

---

## 9. Sync coverage (security‑critical)

**Server‑side (verified live):**
| Scenario | Result |
|---|---|
| Basic (`hasOnlineBackup=0`) → `GET /sync/full` | ✅ **403** (blocked) |
| Pro → `GET /sync/full` | ✅ 200 |
| Enterprise → `GET /sync/pull` | ✅ 200 |
| Staff (sub‑user) → `GET /sync/full` | ✅ 403 (sub‑users blocked from full sync) |
| **Basic tenant server‑side data after activity** | ✅ **0 rows** (categories/items/sales) — nothing leaked |

**Client‑side (verified by code + tests):**
- Centralized `SyncService.canSync()` = desktop **AND** token **AND** `hasOnlineBackup` **AND** reachable.
- All **11 providers' `_canSync()`** use the consistent `isOnline && hasOnlineBackup` gate (the prior SYNC‑11 inconsistency is fixed).
- **Live e2e round‑trip (Pro):** local create → push → `serverId` cached → server `/sync/pull` returns it → pull repopulates local ✅. DB confirms the client‑pushed `LiveE2E` category landed under the Pro tenant.
- **Sync‑engine unit tests (26):** parents‑before‑children push with FK uuids, tombstones for deletes, pull upserts+deletions, pull does **not** clobber pending local edits, inbound FK remap, outbound parent‑uuid payload — **all pass**.

**Verdict:** the "Basic must never sync" requirement holds at **both** server (403) and client (`_canSync` false) layers, with defense‑in‑depth. ✅

---

## 10. Security coverage & audit re‑verification

**Re‑verification of the 2026‑06‑09 audit (runtime‑tested against the rebuilt system):**

| Audit ID | Finding | Status |
|---|---|---|
| SEC‑01 | Guessable JWT secret / no alg pin | ✅ **FIXED** (96‑char secret, weak‑list, HS256 pin, fail‑fast) |
| AUTH‑01 | Registration role/parentId mass‑assignment | ✅ **FIXED** (forced owner/null; verified in DB) |
| AUTH‑02 | No authz on `/users` | ✅ **FIXED** (`requireOwner`; staff create user → 403) |
| AUTH‑03 | JWT never revalidated / no revocation | ✅ **FIXED** (`tokenVersion`; suspend → immediate 401) |
| AUTH‑04 | Enumeration + weak password | ✅ **FIXED** (generic dup msg, min‑8, super‑admin must‑reset) |
| TEN‑01/02 | Tenant isolation / cross‑tenant IDOR | ✅ **FIXED** (ownerId scoping; cross‑tenant GET/PUT/DELETE → 404; cross‑tenant sale → 400) |
| FIN‑01 | Server trusts client money totals | ✅ **FIXED** (recomputed; bogus `finalAmount:1` → stored 2000) |
| FIN‑02 | Non‑atomic stock / oversell | ✅ **FIXED** (atomic guard; oversell → 409) |
| FIN‑03 | Duplicate invoice | ✅ **FIXED** (unique key + idempotency; no double decrement) |
| FIN‑04 | creditBalance client‑overwritable / not reversed | ✅ **FIXED** (derived; reversed on delete) |
| FIN‑05 | No committed schema / FKs / DECIMAL | ✅ **FIXED** (schema.sql: 41 FKs, DECIMAL, unique keys) |
| FIN‑06 | Multi‑row writes without transactions | ✅ **FIXED** (`pool.withTransaction`) |
| FIN‑07 | Hard deletes | ✅ **FIXED** (soft‑delete `isDeleted`) |
| FIN‑08 | Subscription lifecycle not atomic | ✅ mostly FIXED (transactional approve + proration) — but see BUG‑03 |
| SUB‑01 | `checkSubscriptionAccess` dead code | ✅ **FIXED** (mounted; expired → 402) |
| SUB‑02 | Plan limits unenforced | ✅ **FIXED** (maxItems enforced → 403) |
| SUB‑03 | `hasOnlineBackup` client‑only | ✅ **FIXED** (server 403 on no‑backup sync) |
| SUB‑05 | Free‑text subscription status | ✅ FIXED (enum + whitelist) |
| SYNC‑01..06 | No real sync engine | ✅ **FIXED** (rebuilt `lib/sync/*`; unit + live tests pass) |
| SYNC‑11 | Inconsistent `_canSync` | ✅ FIXED (standardized across 11 providers) |
| INJ‑01 | Blog JSON‑LD stored XSS | ✅ **FIXED** (payload escaped/sanitized on public page) |
| INJ‑03 | CORS `*` | ✅ FIXED (restricted) |
| INJ‑04 | No rate limit / helmet | ✅ FIXED (both present) |
| INJ‑08 | Release path traversal | ✅ FIXED (path‑confinement check) |

**Not runtime‑re‑verified (code‑level only / out of automated scope):** INJ‑02 (SVG upload filter), INJ‑05/06 (upload magic‑byte validation), SUB‑04 (desktop offline `_applyBasicPlan` grace), SYNC‑13 (per‑device local scoping). Recommend a follow‑up targeted pass.

**Additional live security checks (all pass):** no‑token → 401, bad token → 401, suspended‑then‑reactivated token correctly stays revoked until fresh login, non‑admin → `/system-*` 403.

---

## 11. Desktop app (macOS) results

- `flutter analyze`: **0 errors** (95 info/warning lints — deprecated `withOpacity`, unused imports, missing `key:` params).
- `flutter build macos --debug`: ✅ compiles & produces launchable `.app`.
- App launches ✅.
- **Integration test (`integration_test/app_login_test.dart`) on `-d macos`: ✅ PASS** — boots → splash → routes to the **Register** screen (correct offline‑first behavior: empty local DB ⇒ no local owner ⇒ setup/registration) and renders an interactive auth form.
- Note: macOS uses the **native sqflite plugin** (not FFI — `main.dart` only FFI‑inits Windows/Linux); works correctly on macOS.

---

## 12. iOS app (iPhone 16e simulator) results

- `flutter build` for simulator (pod install + Xcode build): ✅ compiles.
- **Integration test on iPhone 16e: ✅ PASS** — boots → **Login** screen (online‑only) → **live login as Pro succeeded → navigated to dashboard**. Full mobile auth flow verified end‑to‑end against the local backend.
- **Issues surfaced during mobile post‑login load** (real, see bugs): plans fetch 401 (BUG‑04), a repairs parse error (BUG‑06), a transient subscription‑status 401 (BUG‑07).

---

## 13. Performance

| Operation | Latency |
|---|---|
| `GET /health`, `/categories`, `/items`, `/sales`, `/customers`, `/subscriptions/me` | **2.5–3.7 ms** |
| `GET /sync/pull` (multi‑table) | 15.5 ms (heaviest) |
| `POST /sales` (transactional write) | 11 ms |
| DB join (sales+customer) | 1.6 ms |
| DB scan (items) | 0.2 ms |

No slow operations at the seeded/test data scale. **Not load‑tested at volume** (out of scope) — recommend a volume/concurrency pass before high‑traffic launch. Flutter cold‑start not separately benchmarked; first iOS build (~1–2 min) and macOS build complete normally.

---

## 14. Bugs found

### BUG‑01 — Duplicate barcode/tag silently **overwrites** an existing item  · Medium
- **Where:** `controllers/itemController.js:111‑115` (`INSERT … ON DUPLICATE KEY UPDATE`).
- **Repro:** create item A with `barcode:"X"`; create item B with `barcode:"X"` → returns 201 "created", but **no new row** — item A's row is overwritten with B's data (verified: 1 row, name flipped A→B).
- **Cause:** the upsert (intended for `(ownerId,uuid)` sync idempotency) also triggers on the `uq_items_owner_barcode`/`uq_items_owner_tag` unique keys, so a barcode/tag collision updates the colliding row.
- **Expected:** reject the duplicate (409) or create a distinct item.
- **Fix:** scope the `ON DUPLICATE KEY UPDATE` to the uuid key only (e.g., pre‑check uuid, or use `INSERT … ON DUPLICATE KEY UPDATE` only after confirming the conflict is the uuid), and return 409 on barcode/tag collisions.

### BUG‑02 — `PUT /items/:id` nulls fields omitted from the payload  · Medium
- **Where:** `controllers/itemController.js` update path.
- **Repro:** create item with `barcode/tagNumber/purity`; `PUT` with only `{name,quantity}` → barcode, tagNumber, purity become **NULL**.
- **Expected:** partial update preserves unspecified fields (or document that full object is required).
- **Fix:** `COALESCE(?, column)` for optional fields, or require/echo the full object. (The Flutter UI may always send the full object, masking this; still fragile for any partial client.)

### BUG‑03 — `getMySubscription` returns the latest row **regardless of status**  · Medium
- **Where:** `controllers/subscriptionController.js:13‑25` (`WHERE userId=? ORDER BY id DESC LIMIT 1`, no status filter).
- **Repro:** Enterprise owner requests an upgrade/downgrade → admin **rejects** it → `GET /subscriptions/me` now returns the **Rejected** row (wrong plan, `hasOnlineBackup=0`), shadowing the still‑Active Enterprise row.
- **Impact:** client shows the wrong plan and — because the client reads `hasOnlineBackup` from this endpoint — **could stop syncing for a paying customer**. (Server write/sync enforcement still uses the correct Active row, so no data loss, but client UX/sync degrades.)
- **Fix:** select the current subscription with `WHERE status IN ('Active','Grace') ORDER BY endDate DESC LIMIT 1`.

### BUG‑04 — Mobile **plans fetch fails (401)**  · Medium
- **Where:** route `routes/subscriptionRoutes.js:9` (`/subscriptions/plans`, intended public) is shadowed by the mount‑level `tenant` (auth) middleware at `index.js:181`; the Flutter mobile service calls it **without a token**.
- **Repro:** iOS login → app loads → `PLANS: ❌ 401 "Access denied. No token provided."` → "Could not load plans on mobile."
- **Impact:** mobile pricing/plan selection screen cannot load plans.
- **Fix:** either (a) point the client at the working public route `/api/v1/public/plans`, or (b) remove the auth requirement from `/subscriptions/plans`. Currently `/subscriptions/plans` is a dead/misleading route.

### BUG‑05 — Mobile‑app gate (`hasMobileApp`) **not enforced**  · Low (product decision)
- **Where:** no references to `hasMobileApp` anywhere in backend logic; not surfaced in `/subscriptions/me`.
- **Impact:** a **Basic** ("no mobile app") tenant can log into and use the mobile app / API freely → the paid‑tier mobile feature isn't gated (revenue/feature leak).
- **Fix:** surface `hasMobileApp` in the subscription payload and gate the mobile app at launch (client) and, for defense‑in‑depth, add a server check on a mobile‑identifying header/route.

### BUG‑06 — Mobile repairs load error  · Low (needs repro)
- **Observed:** during the iOS dashboard load — `❌ LOAD REPAIRS ERROR: type '_Map<String, dynamic>' is not a subtype of type 'String?'`.
- **Note:** the repair model uses a safe `parseString` and the `/repairs` API response is clean scalars, so the exact trigger wasn't pinned in this pass. **Recommend reproduction** on a mobile dashboard with repair data; check the mobile dashboard's repair mapping for an unsafe cast.

### BUG‑07 — Transient mobile subscription‑status 401 on first load  · Low (possibly test‑timing)
- **Observed:** `STATUS: ❌ 401 "Invalid or expired token"` immediately post‑login on mobile, then recovers.
- **Note:** likely a startup race (status refresh firing before the token is fully propagated) or a test‑timing artifact. Recommend repro on a real device session.

### BUG‑08 — Legacy migrations inconsistent with `schema.sql`  · Low (repo hygiene / deploy risk)
- **Where:** `scripts/migrations/2026_05_24_drop_unused_plan_columns.sql` drops `maxUsers`/`maxCustomers` that `schema.sql` defines and **SUB‑02 relies on**; `…_align_with_local_v4.sql` references renamed column `newJewelleryValue` → errors.
- **Impact:** following CLAUDE.md's "apply migrations" steps **after** `schema.sql` removes columns the app needs (quota enforcement breaks). A fresh deploy that follows the documented sequence is broken.
- **Fix:** retire/rewrite the legacy migrations; make `schema.sql` the single source of truth and update CLAUDE.md's setup steps.

---

## 15. Final summary

- **Total checks executed:** ~150 (130+ live API/DB assertions across `api_smoke.mjs` + `api_extra.mjs` + manual probes; 27 Flutter tests; 2 platform integration runs).
- **Passed:** ~141.
- **Failed (real bugs):** **7** (BUG‑01..07) + 1 repo‑hygiene finding (BUG‑08). **0 Critical, 4 Medium, 4 Low.**
- **Warnings:** 95 Flutter analyzer lints (non‑blocking); console‑only backend logging; no load/volume testing.
- **Critical issues:** **none found.** All 14 prior‑audit Criticals verified **FIXED**.

**Bottom line:** This is a **major turnaround** from the 2026‑06‑09 audit — the server now enforces auth, tenancy, money/stock integrity, subscription/sync gating, and quotas, and the sync engine is rebuilt and passes a live round‑trip. Remaining work is a short, well‑scoped list of Medium bugs (item upsert/overwrite, partial‑update nulling, subscription "current row" selection, mobile plans 401) plus a product decision on the mobile‑app gate and migration cleanup.

---

## 16. Appendix — artifacts created & temporary changes

**New (kept as deliverables):**
- `gold_backend/scripts/seed_qa.js` — 3‑tier plans + accounts seeder.
- `gold_backend/scripts/qa/api_smoke.mjs` (+ `results-latest.json`) — main endpoint harness.
- `gold_backend/scripts/qa/api_extra.mjs` — quota/XSS/AUTH‑03/FK supplementary harness.
- `gold_system/integration_test/app_login_test.dart` — macOS/iOS boot+login integration test.
- `gold_system/pubspec.yaml` — added `integration_test` dev dependency.

**Temporary (reverted):**
- `gold_system/lib/core/api_constants.dart` — base URL pointed to `localhost:3000` during testing, **reverted to production**.
- `test/sync_live_e2e_test.dart` login creds — temporarily set to the Pro account for the live run, **reverted**.

**Left running (local sandbox; safe to stop):**
- MariaDB on `:3307` (datadir `/tmp/goldmysql/data`) and the backend on `:3000`. Stop with: `pkill -f "node index.js"` and shut down the `:3307` mysqld. **The shared XAMPP `:3306` instance and the remote production DB were never touched.**
