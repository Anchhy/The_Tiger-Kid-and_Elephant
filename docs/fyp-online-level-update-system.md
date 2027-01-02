# University Final Year Project Documentation — Online Level Update System

**Project:** *The Tiger, Kid, and Elephant* (ខ្លា កុមារ និងដំរី)  
**Repository:** `https://github.com/Anchhy/The_Tiger-Kid-and_Elephant.git`  
**Live Supabase Project:** `https://vmvtcmrydcdntyjouwkr.supabase.co` (`ap-southeast-1` Singapore)

---

## 1. System Architecture

The Online Level Update System enables educators and game administrators to design, validate, preview, and publish new or updated Khmer educational maze levels over the air (OTA) to Android players **without rebuilding or reinstalling the Android APK**, while preserving **100% offline gameplay**.

```mermaid
flowchart TB
    subgraph Studio["Admin Level Studio (Flutter Web / Desktop - lib/admin_main.dart)"]
        Grid["2D Visual Maze Editor + Undo/Redo"]
        Props["Difficulty, Lives, Score & Khmer Gate Editor"]
        AdminVal["Shared LevelPackageValidator"]
        LivePreview["Embedded Flame Preview (VillageTrailGame)"]
        Grid --> AdminVal
        Props --> AdminVal
        AdminVal --> LivePreview
    end

    subgraph Cloud["Supabase Cloud Backend (ap-southeast-1)"]
        Auth["Supabase Auth + admin_profiles Allowlist"]
        PG[("PostgreSQL 17 + Row-Level Security\nlevels / level_versions / publish_audit_log")]
        View["Security-Invoker View:\npublished_levels_manifest"]
        Store[("Supabase Storage Bucket:\npublished-levels (JSON + Assets)")]
        Auth --> PG
        PG --> View
        Auth --> Store
    end

    subgraph Mobile["Android Mobile Game (Flutter + Flame - lib/main.dart)"]
        OTA["LevelUpdateService (Startup & Selector Sync)"]
        Stage["Quarantined .staging/ + SHA-256 + Puzzle Dry-Run"]
        Cache[("Local AppSupport Cache\ninstalled/<levelId>/v<N>/package.json")]
        APK[("Bundled APK Fallback\nassets/data/mazes/level_01..03.json")]
        Save[("SharedPreferences\nplayer_progress (Unlocks & Best Scores)")]
        Loader["Layered MazeLevelLoader"]
        Game["VillageTrailGame + KhmerPuzzleScreen"]

        OTA --> Stage
        Stage -->|"Atomic active_manifest.json swap"| Cache
        Cache --> Loader
        APK -->|"Automatic fallback"| Loader
        Loader --> Game
        Save <--> Game
    end

    AdminVal -->|"RPC publish_level_package()"| PG
    AdminVal -->|"HTTPS Upload"| Store
    View -->|"Public Read (<2 KB Manifest)"| OTA
    Store -->|"Delta Download (only if remote.version > local)"| Stage
```

---

## 2. Use Case Diagram

```mermaid
flowchart LR
    Admin["Administrator / Teacher"]
    Player["Android Student Player"]

    Admin --> A1["Authenticate via Supabase Admin Login"]
    Admin --> A2["Create Level or Load Existing Version"]
    Admin --> A3["Paint Walls, Paths, Kid, Tiger, Elephant & Gates"]
    Admin --> A4["Edit Khmer Vocabulary & Gate Puzzle Modes"]
    Admin --> A5["Configure Lives, Scoring, Speed & Angkor Skin"]
    Admin --> A6["Validate & Play-Test Live in Browser"]
    Admin --> A7["Save Draft / Publish / Unpublish / Archive"]

    Player --> P1["Play Bundled & Cached Levels Offline"]
    Player --> P2["Detect & Download Newer Published Levels"]
    Player --> P3["Play Updated Level Without Reinstalling APK"]
    Player --> P4["Keep Unlocks & Best Scores Across Updates"]
```

---

## 3. Data Flow Diagram (Publish → OTA Sync → Offline Gameplay)

```mermaid
sequenceDiagram
    actor Admin
    participant Studio as Admin Level Studio
    participant Supabase as Supabase (Auth + Postgres + Storage)
    participant Android as Android Game (LevelUpdateService)
    participant Disk as Device Storage (Staging / Cache / APK)

    Admin->>Studio: Edit Level 3 on Visual Grid & Click "Publish"
    Studio->>Studio: LevelPackageValidator (Maze BFS + Khmer Puzzle Dry-Run + SHA-256)
    Studio->>Supabase: Upload package.json to Storage & Call RPC publish_level_package()
    Supabase->>Supabase: Check private.is_admin() -> Archive v1 -> Commit Published v2

    Android->>Disk: Mount active cached levels + bundled APK levels immediately
    Android->>Supabase: GET /rest/v1/published_levels_manifest
    Supabase-->>Android: [{level_id: "level_03", version: 2, sha256_checksum: "..."}]
    Android->>Android: Detect remote v2 > local v1
    Android->>Supabase: Download level_03 v2 JSON & any new assets
    Android->>Disk: Write to .staging/level_03_1/package.json
    Android->>Android: Verify SHA-256 + LevelConfig.validateMaze() + Khmer Puzzle Trial
    Android->>Disk: Write installed/level_03/v2/package.json & Atomically rename active_manifest.json
    Android->>Android: Invalidate MazeLevelLoader("level_03") & Show "v2" Badge on Level Card
```

---

## 4. Database Schema & Row-Level Security (PostgreSQL 17)

Full SQL DDL lives in [20261228155000_online_level_update_system.sql](file:///home/anchhy/tiger_kid_elephant/supabase/migrations/20261228155000_online_level_update_system.sql):

| Object | Type | Purpose & Security Policy |
| :--- | :--- | :--- |
| `private.is_admin()` | Function | Non-exposed helper checking `(select auth.uid())` against `public.admin_profiles` (`search_path = ''`, revoked from `anon`). |
| `public.admin_profiles` | Table (RLS) | Explicit allowlist of administrator UUIDs and roles (`admin`, `editor`). Never relies on user-editable JWT `user_metadata`. |
| `public.levels` | Table (RLS) | Master catalog (`level_id`, `sort_order`, `status`, `latest_version`, `published_version`). `anon` can `SELECT` only where `status = 'published'`. |
| `public.level_versions` | Table (RLS) | Immutable version history (`package_json`, `sha256_checksum`, `lifecycle_state`). `anon` can `SELECT` only the active published version. |
| `public.publish_audit_log` | Table (RLS) | Immutable audit trail of `save_draft`, `publish`, `unpublish`, and `archive` actions. Admin-only access. |
| `public.published_levels_manifest` | View (`security_invoker = true`) | Lightweight (< 300 bytes/row) manifest polled by Android devices to detect version updates without downloading full JSON blobs. |
| `published-levels` | Storage Bucket | Public-read CDN bucket (`<= 2 MB`, JSON & PNG/WebP/JPEG only). Write/update/delete policies restricted to `private.is_admin()`. |

---

## 5. Offline Architecture: Four Level Tiers

1. **Bundled APK Levels (`assets/data/mazes/level_01..03.json`):** Read-only baseline packaged inside the Android `.apk`. Guarantees immediate offline gameplay on a fresh install with zero internet access.
2. **Published Remote Levels (Supabase):** Cloud versions marked `status = 'published'`. Draft, unpublished, and archived versions are filtered out by PostgreSQL RLS.
3. **Downloaded (Staged) Levels (`.staging/<levelId>_<nonce>/`):** Temporary quarantine directory used during network download and validation. Never exposed to `MazeLevelLoader`. Deleted automatically in `finally` blocks so dropped Wi-Fi or malformed data can never corrupt local storage.
4. **Active Cached Levels (`installed/<levelId>/v<N>/package.json` + `active_manifest.json`):** Verified levels activated via atomic temporary-file `rename()`. Retains `previousVersion` metadata so if a file is ever damaged on disk, [local_level_cache.dart](file:///home/anchhy/tiger_kid_elephant/lib/features/level_updates/storage/local_level_cache.dart) automatically rolls back to the prior cached version or the Bundled APK Level while leaving `SharedPreferences` (`player_progress`) untouched.

---

## 6. Security Design

- **No Admin Secrets in APK:** Android builds contain only the public project URL and `sb_publishable_...` key. Even if extracted from the APK, PostgreSQL RLS blocks every `INSERT`, `UPDATE`, `DELETE`, and draft `SELECT` (`HTTP 401 / SQLSTATE 42501`).
- **No Arbitrary Code Execution:** Downloaded packages are pure JSON data validated by [level_package_validator.dart](file:///home/anchhy/tiger_kid_elephant/lib/features/level_updates/services/level_package_validator.dart) (512 KB cap, canonical SHA-256 verification, relative-path traversal rejection, HTTPS-only remote asset URLs, `LevelConfig.validateMaze()` BFS path checks, `puzzleTimeSpeedMultiplier == 0.0`, and Khmer puzzle generation dry-runs).

---

## 7. Testing Plan & Executed Coverage

| Test Layer | Location | What It Verifies |
| :--- | :--- | :--- |
| **Unit Tests** | [level_package_and_cache_test.dart](file:///home/anchhy/tiger_kid_elephant/test/features/level_updates/level_package_and_cache_test.dart) | Canonical SHA-256 determinism, Level 3 JSON package validation, tampered hash rejection, path traversal & HTTP blocking, open-boundary & unsolvable-Khmer-gate rejection, atomic cache install, disk corruption rollback, new Level 4 OTA delivery, and cache clearing. |
| **End-to-End Widget & Workflow Tests** | [end_to_end_ota_and_admin_test.dart](file:///home/anchhy/tiger_kid_elephant/test/features/level_updates/end_to_end_ota_and_admin_test.dart) | Admin auth (`401` unauthenticated, `403` non-admin, `200` verified admin), visual grid painting, Undo/Redo, draft saving, `422` invalid-publish block, live `AdminDashboardScreen` publish of Level 3 `v2` → `LevelSelectionScreen` OTA banner detection → `ទាញយកឥឡូវ` install → progress preservation → offline cold-restart Flame gameplay, and multi-life (`initialLives > 1`) respawn mechanics. |
| **Real Android Device / Emulator Testing** | `integration_test/level_one_test.dart` & Manual APK Checklist | Install APK → play Level 3 v1 → publish Level 3 v2 from Admin Studio → reopen Level Selection on Android → tap **ទាញយកឥឡូវ** → enable Airplane Mode → play Level 3 v2 offline. |

---

## 8. Beginner-Friendly Ubuntu Deployment Guide

### Step 1 — Create Your First Administrator Account in Supabase
1. Open your Supabase project dashboard: `https://supabase.com/dashboard/project/vmvtcmrydcdntyjouwkr/auth/users`
2. Click **Add user → Create new user**, enter your admin email (e.g., `anchhy@admin.edu.kh`) and a strong password, and check **Auto Confirm User**.
3. Open **SQL Editor** in Supabase and register that user in `public.admin_profiles`:
   ```sql
   insert into public.admin_profiles (user_id, email, role)
   select id, email, 'admin'
   from auth.users
   where email = 'anchhy@admin.edu.kh'
   on conflict (user_id) do update set role = 'admin';
   ```

### Step 2 — Run or Deploy the Admin Level Studio (Ubuntu)
- **Run locally on Ubuntu Desktop or Chrome:**
  ```bash
  cd ~/tiger_kid_elephant
  flutter run -d linux -t lib/admin_main.dart
  # or in Chrome:
  flutter run -d chrome -t lib/admin_main.dart
  ```
- **Build static production web bundle for free hosting (GitHub Pages / Cloudflare Pages / Vercel):**
  ```bash
  flutter build web --release -t lib/admin_main.dart \
    --dart-define=SUPABASE_URL=https://vmvtcmrydcdntyjouwkr.supabase.co \
    --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_ZVHBipYp_cGEmGWyu4uN0Q_GD_TeBx5
  ```
  Upload `build/web/` to Cloudflare Pages, Vercel, or GitHub Pages (`$0/month`).

### Step 3 — Build & Install the OTA-Enabled Android APK (Ubuntu)
```bash
cd ~/tiger_kid_elephant
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://vmvtcmrydcdntyjouwkr.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_ZVHBipYp_cGEmGWyu4uN0Q_GD_TeBx5
```
Install on a USB-connected Android phone (or emulator):
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Step 4 — Verify the Complete FYP Demonstration Scenario
1. Open the installed Android app, unlock or open **Level Selection**, and note **Level 3**.
2. Open the **Admin Level Studio** (`flutter run -d linux -t lib/admin_main.dart`), click **Sign In**, and sign in with your admin email/password.
3. Select `level_03`, edit the maze on the visual grid (or update its Khmer title / lives / gate word), click **Preview** to test in Flame, then click **Publish → Publish Live**.
4. On the Android phone (without reinstalling the APK!), tap the top-right cloud sync button (or reopen **Level Selection**).
5. Tap **ទាញយកឥឡូវ** on the golden update banner — watch the progress bar verify and activate `v2`, turn **Airplane Mode ON**, and tap **កម្រិតទី៣** to play the updated Level 3 offline!
