# Maintenance, Live Testing & API Discovery

`dart_ytmusic_api` talks to YouTube Music's undocumented Innertube API (`https://music.youtube.com/youtubei/v1/*`, plus `ANDROID_MUSIC` for timed lyrics). Because YouTube changes client versions, renderers, browse IDs, and auth headers without notice, this runbook defines the repeatable procedure to **detect drift**, **discover new endpoints/fields**, and **port fixes or features** into the library safely.

---

## 1. Quick Commands

Run all commands from the repository root:

```bash
# Offline verification (matches CI in .github/workflows/dart.yml)
dart analyze
dart test

# Live config & drift check (prints presence/lengths only, never secrets)
dart run tool/dump_raw.dart config

# Live smoke tests — guest (local-only; skipped by default `dart test`)
YTM_LIVE_TESTS=1 dart test -t live

# Live smoke tests — signed-in read-only (account info, library pages, add-to-playlist targets)
YTM_LIVE_TESTS=1 YTM_COOKIES="$(cat tool/.cookies)" dart test -t live

# Live smoke tests — signed-in playlist CRUD round-trip (creates & deletes a private playlist)
YTM_LIVE_TESTS=1 YTM_LIVE_MUTATIONS=1 YTM_COOKIES="$(cat tool/.cookies)" dart test -t live

# Raw Innertube capture + schema inventory + fixture sanitization
dart run tool/dump_raw.dart home --inspect --sanitize
dart run tool/dump_raw.dart raw browse '{"browseId":"FEmusic_explore"}' --inspect
dart run tool/dump_raw.dart library playlists --cookies-file tool/.cookies --inspect --sanitize
dart run tool/dump_raw.dart timed-lyrics dQw4w9WgXcQ --inspect
```

`tool/dump_raw.dart` supports global flags anywhere in `argv`:

| Flag | Purpose |
|---|---|
| `--cookies-env <VAR>` | Load the `Cookie` header from an environment variable (e.g. `YTM_COOKIES`). |
| `--cookies-file <PATH>` | Load the `Cookie` header from a local gitignored file (e.g. `tool/.cookies`). |
| `--gl <COUNTRY>` | Override geolocation (`US`, `IT`, ...). |
| `--hl <LANG>` | Override response language (`en`, `it`, ...). |
| `--inspect` | Print a schema summary listing `*Renderer`, `MUSIC_PAGE_TYPE_*`, `MUSIC_VIDEO_TYPE_*`, and `FEmusic_*` tokens not yet in the library's known set. |
| `--sanitize` | Strip tracking/context noise and redact PII/session fields; writes `tool/output/<name>_sanitized.json`. |

---

## 2. Periodic Health Check & Drift Detection

Run this checklist before a release, after bumping `dart_ytmusic_api` in a host app (e.g. Sonora), or when a regression is reported:

1. **Check live `ytcfg` vs fallback config**
   ```bash
   dart run tool/dump_raw.dart config
   ```
   Confirm:
   - `VISITOR_DATA` is `set (...)`.
   - `INNERTUBE_CLIENT_VERSION` is fresh and close to the fallback in `lib/yt_music.dart` (update the fallback periodically if it drifts by several months).
   - No `"not optimized for your browser"` warning is printed. If it appears, update the Chrome User-Agent and `sec-ch-ua` headers in `lib/yt_music.dart`.
2. **Check `ANDROID_MUSIC` override for timed lyrics**
   ```bash
   dart run tool/dump_raw.dart timed-lyrics <videoId> --inspect
   ```
   If timed lyrics stop returning `lyricsData`, bump `androidClientVersion` in `lib/enums.dart` to a current YouTube Music Android client version.
3. **Run local live smoke tests**
   ```bash
   YTM_LIVE_TESTS=1 dart test -t live
   ```
   Live tests are **local-only** (not run on GitHub Actions, where YouTube often rate-limits or blocks runner IPs).

---

## 3. Churn & Fragility Map (Symptom → Area → Files)

| Churn | Symptom | What Usually Changed | Files to Check |
|---|---|---|---|
| **High** | `"not optimized for your browser"` or HTTP 403/400 on init | Outdated Chrome UA / `sec-ch-ua` or `INNERTUBE_CLIENT_VERSION` | `lib/yt_music.dart` |
| **High** | `getTimedLyrics` returns `null` | `ANDROID_MUSIC` client version retired or `lyricsData` moved | `lib/enums.dart`, `lib/yt_music.dart` |
| **High** | Search drops a result type (e.g. Podcasts, Profiles) | New localized/renamed section label or shelf renderer | `lib/parsers/search_parser.dart`, `lib/parsers/parser.dart`, `lib/enums.dart` |
| **High** | Playlist / Artist pagination stops early or loops | Continuation token moved between shapes (`String`, `List`, map) | `lib/utils/continuation_token.dart`, `lib/parsers/playlist_parser.dart`, `lib/parsers/artist_parser.dart` |
| **Medium** | Missing explicit badge, grey-out state, `isSaved`, or `likeStatus` | Badge or `frameworkUpdates` / `likeStatusEntity` selector changed | `lib/utils/filters.dart` |
| **Medium** | Missing collaboration credits | Artist `runs` structure changed | `lib/utils/artists.dart` |
| **Medium** | Unavailable album track no longer resolves | Watch-page `rel=canonical` HTML format changed | `lib/utils/playable_video_id.dart` |
| **Medium** | Library page empty or chips/sorts missing | `FEmusic_*` browse ID, chip cloud, or sort renderer changed | `lib/enums.dart`, `lib/parsers/library_parser.dart` |
| **Auth** | Signed-in calls fail with 401/403 or appear logged out | `SAPISIDHASH` variant, `SOCS=CAI`, `LOGIN_INFO` rotation, or `DATASYNC_ID` (`onBehalfOfUser`) | `lib/utils/sapisid.dart`, `lib/utils/auth_cookies.dart`, `lib/yt_music.dart` |

---

## 4. Discovering New YouTube Music Features & APIs

### Step A — Capture in Browser DevTools

1. Open `https://music.youtube.com` in Chromium/Chrome DevTools → **Network** tab.
2. Enable **Preserve log** and filter by `/youtubei/v1/`.
3. Perform the action for the new feature (new Explore shelf, Library tab/chip/sort, badge, playlist/account mutation, etc.).
4. Inspect the matching request and note:
   - **Endpoint path** after `/youtubei/v1/` (e.g. `browse`, `next`, `playlist/get_add_to_playlist`, `like/like`).
   - **Request payload** fields (`browseId`, `params`, `continuation`, `formData`, `actions`, `target`).
   - **Extra headers** (`X-Goog-AuthUser`, `X-Goog-PageId`, `Authorization`).
   - **Response JSON** (new `*Renderer`, `MUSIC_PAGE_TYPE_*`, `MUSIC_VIDEO_TYPE_*`, `FEmusic_*`, or `entityBatchUpdate` mutations).

### Step B — Replay & Scan with `tool/dump_raw.dart`

Replay the endpoint directly and flag unknown schema tokens:

```bash
# Guest
dart run tool/dump_raw.dart raw browse '{"browseId":"FEmusic_explore"}' --inspect

# Authenticated (using a local gitignored cookie file)
dart run tool/dump_raw.dart raw <endpoint> '<json-body>' --cookies-file tool/.cookies --inspect --sanitize
```

Review the `--inspect` report for:
- `Unknown renderers`
- `Unknown MUSIC_PAGE_TYPE_*`
- `Unknown MUSIC_VIDEO_TYPE_*`
- `Unknown FEmusic_* browseIds`

Update the known sets in `tool/schema_inspector.dart` whenever you add support for a newly discovered token.

### Step C — Track Upstream Innertube Ecosystems

When investigating sudden changes or looking for newly discovered endpoints/params, cross-check:
- [`sigma67/ytmusicapi`](https://github.com/sigma67/ytmusicapi) (Python)
- `InnerTubeX` / `Metrolist`
- [`ts-npm-ytmusic-api`](https://github.com/zS1L3NT/ts-npm-ytmusic-api) (original upstream port)

---

## 5. Checklist to Port a Fix or New Feature

1. **Capture** the real payload with `tool/dump_raw.dart ... --inspect --sanitize`.
2. **Trim** the sanitized JSON to the minimal subtree needed to reproduce the shape and save it under `test/fixtures/<descriptive_name>.json`.
3. **Implement in dependency order**:
   1. `lib/enums.dart` — new `FEmusic_*` browse IDs, `searchParams*`, `PageType`, enums, or `androidClientVersion`.
   2. `lib/utils/` — shared helpers (`filters.dart`, `artists.dart`, `continuation_token.dart`, `auth_cookies.dart`, `sapisid.dart`).
   3. `lib/parsers/` — static parser methods using `traverse` / `traverseList` / `traverseString` (never throw on missing optional fields).
   4. `lib/types.dart` — model fields and `fromMap` constructors (no codegen).
   5. `lib/yt_music.dart` — public method using `constructRequest`.
   6. `lib/dart_ytmusic_api.dart` — export any new public file.
   7. `tool/schema_inspector.dart` — register newly supported renderers, page types, video types, or browse IDs.
4. **Add tests**:
   - Offline fixture-based unit test in `test/` covering the new/fixed shape.
   - Structural check in `test/live_smoke_test.dart` if it is a new public endpoint.
5. **Update docs**:
   - `README.md` (API Methods / Data Fields).
   - `AGENTS.md` (only if an invariant or file role changed).
   - `CHANGELOG.md` (for user-visible behavior changes).
6. **Verify**:
   ```bash
   dart analyze
   dart test
   dart pub publish --dry-run
   YTM_LIVE_TESTS=1 dart test -t live
   ```

---

## 6. Cookie & Secret Hygiene

- **Never commit**:
  - `tool/output/` (already gitignored).
  - `tool/.cookies` or any `tool/*.cookies` file (gitignored).
  - `.env` files, `Cookie` headers, `SAPISID`, `LOGIN_INFO`, `DATASYNC_ID`, `USER_SESSION_ID`, `VISITOR_DATA`, or real account emails/handles.
- Always run `--sanitize` when turning a live dump into a fixture. Note that `--sanitize` intentionally **keeps `frameworkUpdates`** because parsers read `likeStatusEntity` from it.
- Before committing any new fixture under `test/fixtures/`, review `git diff test/fixtures/` to confirm no personal account data or auth tokens remain.
