# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository layout

This is a two-project monorepo for a **jewellery shop POS / management SaaS** (product name "Jewellery Manager"):

- **`gold_system/`** — Flutter client. Dart package name is **`assan_jewel`** (so imports are `package:assan_jewel/...`, not `gold_system`). Targets desktop (Windows/Linux/macOS), mobile (Android/iOS), and web from one codebase.
- **`gold_backend/`** — Node.js (Express 5) + MySQL REST API. The SaaS backend, plus a server-rendered marketing site (landing page, blog, legal pages) in `public/`.
- **`store_assets/`** — app-store listing collateral (Play Store / App Store screenshots, feature graphics, icons) generated from the app's real screens via `node generate.js`; HTML sources in `html/`, copy in `STORE_LISTING.md`. `store_assets/web_screens/` holds raw (unframed) HTML recreations of desktop + mobile screens with shared demo data (`DEMO_DATA.md`, desktop shell in `shell.js`); `node render.js [filter]` renders them via headless Chrome into `gold_backend/public/screenshots/`, which the landing page uses. Re-render when those screens change.

The git repo is rooted at the monorepo top level, but there is no top-level build tooling — each project is built independently.

## The core architectural concept: dual-mode Flutter client

The Flutter app behaves differently per platform, and **almost every feature is implemented twice** because of it:

- **Desktop = offline-first.** Local SQLite (`sqflite` / `sqflite_common_ffi`) is the source of truth. Changes mirror to the backend only when online **and** the subscription includes online backup.
- **Mobile = online-only.** Talks directly to the REST API; no local DB.

Each domain (customers, categories, inventory items, sales, exchanges, old-gold, expenses, repairs, custom-orders, karigars, gold-rates, settings, users, subscriptions) follows the same triad:

1. **Provider** (`lib/providers/<domain>_provider.dart`) — a `ChangeNotifier` that branches on `PlatformHelper.isDesktop` to pick local vs remote.
2. **Local service** (`lib/services/local_<domain>_service.dart`) — SQLite CRUD (desktop only).
3. **Remote service** (`lib/services/server_side_services/remote_<domain>_service.dart`) — HTTP calls to `/api/v1`.

Conventions to preserve when touching this code:

- Providers are wired in `main.dart` via `ChangeNotifierProxyProvider<SubscriptionProvider, ...>` so every provider holds a reference to the subscription. Add new providers the same way.
- **Sync model:** local rows carry `serverId` (nullable) and `isSynced` (0/1). On create/update/delete while sync is allowed, the provider mirrors to the server and stamps `serverId` / `isSynced`. `syncUnsyncedX()` pushes pending local rows; `syncFromServer()` pulls. See `category_provider.dart` as the canonical reference implementation.
- **`_canSync()`** = `NetworkHelper.isConnected()` **AND** `subscriptionProvider.currentSubscription.hasOnlineBackup`. Gate all server mirroring on this.
- UI is split into two trees: `lib/screens/` (desktop) and `lib/mobile_screens/` (mobile), sharing the same providers/services/models. `app_routes.dart` chooses which screen a route maps to via `PlatformHelper`, and `app_pages.dart` wraps non-auth routes in a platform-specific subscription guard (desktop adds `MainLayout`).
- Desktop SQLite schema is versioned in `lib/database/db_helper.dart` (currently **version 6**). Schema changes require bumping the version and adding an `onUpgrade` migration branch. DB file is `jewellery.db` (release) / `jewellery_dev.db` (debug, chosen by `kReleaseMode`); on desktop the directory can be overridden by an installer-written `database_config.txt`. Syncable tables additionally carry `uuid` / `isDeleted` / `deletedAt` / `updatedAt` columns, applied idempotently by `applySyncColumns()` (see the sync engine below).

### Offline sync engine (desktop) — two generations

There are **two** sync mechanisms in the tree; know which you are touching:

1. **Legacy per-domain mirroring** (the `serverId`/`isSynced` model above) — still how most providers push/pull individually via `syncUnsyncedX()` / `syncFromServer()`.
2. **Rebuilt orchestrated engine** in `lib/sync/` — a single entry point (`SyncService.syncAll()`) that PUSHES all pending local changes (deletes children-first, upserts parents-first, with FK→uuid remapping) then PULLS server changes (conflict-aware, inbound FK remap), coalescing concurrent triggers behind a run lock. Layers: `sync_engine.dart` (orchestration + `SyncTransport` abstraction), `sync_logic.dart` / `sync_repository.dart` (pure logic + DB access, unit-tested), `remote_sync_transport.dart` (real REST wiring), `sync_service.dart` (gated wiring: reachability + token + `hasOnlineBackup`, persists the pull cursor in `SharedPreferences`). It uses `uuid` + tombstones (`sync_tombstones`) instead of `isSynced` flags. The engine internals are unit-tested under `gold_system/test/`; the live network round-trip is **not** — smoke-test on a desktop build before migrating providers to it.

### Design system

`lib/design_system/` holds design tokens (`tokens/` — colors, spacing, typography, radius, elevation; barrel `tokens.dart`) and reusable components (`components/` — AppButton, AppCard, AppTable, etc.; barrel `components.dart`). Prefer these over ad-hoc styling.

## Backend architecture

Layered Express MVC with **raw parameterized SQL** (no ORM):

- **`routes/`** → **`controllers/`** → **`models/db.js`** (a single shared `mysql2` connection pool). `index.js` mounts every route under `API_PREFIX = /api/v1`.
- Two API surfaces:
  - **Tenant/business API** — guarded by `verifyToken`. The bulk of the app (`controllers/`, `routes/`).
  - **System/super-admin API** — guarded by `requireSuperAdmin`, lives in `admin_routes/` + `admin_controllers/` (owner management, plans, subscriptions, app releases, blogs, stats). Mounted at `/api/v1/system-*` and `/api/v1/admin/*`.
- Public, unauthenticated routes also exist: server-rendered `/blogs` & `/blogs/:slug`, `/sitemap.xml`, landing-page JSON (`/api/v1/public/plans`, `/api/v1/public/blogs/latest`), and desktop update polling (`/api/v1/releases/latest`).
- File uploads use `multer` (`middleware/upload*.js`), saved under `uploads/` and served at `/uploads`.
- DB pool is configured for timezone **Asia/Karachi (+05:00)** and `utf8mb4`.

### Auth & multi-tenancy (read carefully)

- JWT via `jsonwebtoken`, 7-day expiry. Payload: `{ userId, email, role, parentId }`. Middlewares in `middleware/authMiddleware.js`:
  - `verifyToken` — any authenticated user; attaches `req.user`.
  - `requireSuperAdmin` — requires `role === 'super-admin'`.
- `middleware/subscriptionMiddleware.js → checkSubscriptionAccess` gates write-heavy endpoints; returns **402** when there is no active/non-expired subscription.
- **Roles:** `super-admin` (platform operator), `owner` (tenant root, `parentId = null`, owns the data and the subscription), `admin` / `staff` (sub-users with `parentId` = owner id, inheriting the owner's subscription).
- **Tenancy gotcha:** the *subscription* and *full sync* logic resolve the owner via `ownerId = parentId || id` (sub-users share the owner's plan and data set). But ordinary resource controllers scope rows by `req.user.userId` — the logged-in user, not the owner. When adding tenant-scoped queries, match the existing controller you're extending and be deliberate about which scoping the feature needs.

## Common commands

### Backend (`gold_backend/`)

```bash
npm install
node index.js          # starts on PORT env or 3000; no nodemon/start script
```

- **Database:** MySQL. Local dev typically runs against XAMPP MySQL at `127.0.0.1:3306`, database `gold_db`. Configure via `.env`: `JWT_SECRET`, `DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `DB_PORT`, `NODE_ENV`.
- **Schema setup:** `scripts/schema.sql` is the **canonical, authoritative schema** (all 26 tables, FKs, unique keys, `DECIMAL` money, `plans.hasMobileApp`). Apply it to a fresh DB, then seed:
  ```bash
  mysql -u <user> -p <db> < scripts/schema.sql   # canonical schema (single source of truth)
  node scripts/seedDatabase.js                    # default plans, super-admin, demo owner, baseline settings
  node scripts/seed_blogs.js                       # marketing blog content
  ```
  The files in `scripts/migrations/` are **legacy/historical** upgrade scripts for pre-2026-06 databases only — do **not** run them on top of `schema.sql` (they predate it and would diverge). Seed creates `admin@assan-jewel.local / admin123` (super-admin) and `owner@demo.com / password123` (demo owner).
- **Tests:** none configured (`npm test` intentionally exits 1).
- **Deployment:** Phusion Passenger on shared hosting (see `.htaccess`); startup file `index.js`.

### Flutter client (`gold_system/`)

```bash
flutter pub get
flutter analyze                       # lint (uses flutter_lints)
flutter run -d windows|macos|linux    # desktop (offline-first)
flutter run -d <device>               # mobile (online-only)
flutter build windows|apk|ipa|web     # release builds
flutter pub run flutter_launcher_icons   # regenerate app icons (config in pubspec.yaml)
flutter test                          # runs gold_system/test/ (sync engine, migrations, hardening)
flutter test test/sync_engine_test.dart   # a single test file
flutter test integration_test/<x>.dart -d <device>   # integration tests that drive the real app
```

- **Tests** live in `gold_system/test/` and cover the rebuilt sync engine (`sync_engine_test.dart`, `sync_logic_test.dart`, `sync_repository_test.dart`, `sync_live_e2e_test.dart`), DB migrations (`db_migration_test.dart`), and hardening (`hardening_test.dart`). The legacy per-domain providers and the live sync network round-trip are not covered. Separately, `gold_system/integration_test/` holds `integration_test`-package tests (`app_login_test.dart`, `mobile_gate_test.dart`) that boot the **real** app on a device/desktop and assert the platform-dependent auth/gate routing — they require a running backend (`http://localhost:3000`) and must be run with `-d <device>`, not plain `flutter test`.
- **Pointing the app at a backend:** the API base URL is hardcoded in `lib/core/api_constants.dart` (`https://jewellery.goftechsolutions.com/api/v1`). Edit `baseUrl` / `baseImageUrl` there to target a local backend.
- **Desktop auto-update:** the app compares `AppConstants.appVersion` (`lib/core/app_constants.dart`) against `/api/v1/releases/latest`. Bump `appVersion` on every desktop release.

## Adding a new domain feature (end-to-end checklist)

1. **Backend:** controller in `controllers/`, route file in `routes/` (guard handlers with `verifyToken`, and `checkSubscriptionAccess` for writes), mount it in `index.js` under `/api/v1`.
2. **Flutter model:** `lib/models/<x>_model.dart` with `fromJson`/`toJson` and (for desktop) `serverId` + `isSynced` fields and `copyWith`.
3. **Flutter services:** `local_<x>_service.dart` (SQLite + table in `db_helper.dart`, bump DB version) and `server_side_services/remote_<x>_service.dart` (HTTP, URLs in `api_constants.dart`).
4. **Flutter provider:** branch on `PlatformHelper.isDesktop`, implement `_canSync()`-gated mirroring + `syncUnsyncedX`/`syncFromServer`; register it in `main.dart`.
5. **UI:** desktop screen in `lib/screens/`, mobile screen in `lib/mobile_screens/`, route in `app_routes.dart`.
