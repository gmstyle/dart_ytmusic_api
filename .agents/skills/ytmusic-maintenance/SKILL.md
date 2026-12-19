---
name: ytmusic-maintenance
description: >-
  Runs the dart_ytmusic_api maintenance, drift detection, live smoke-testing,
  and YouTube Music Innertube API discovery workflow. Use when performing a
  periodic health check, checking client/ytcfg drift, diagnosing broken parsers,
  lyrics, or auth, inspecting unknown Innertube renderers/page types/browse IDs,
  or porting new YouTube Music features into dart_ytmusic_api.
---

# YouTube Music API Maintenance (`dart_ytmusic_api`)

Execute repeatable maintenance, live verification, and Innertube API discovery against `dart_ytmusic_api`.

- Full runbook & fragility map: [doc/MAINTENANCE.md](../../../doc/MAINTENANCE.md)
- Repo invariants & file layout: [AGENTS.md](../../../AGENTS.md)

## Prerequisites

- Always run commands from the `dart_ytmusic_api` repository root (especially in multi-workspace sessions).
- Keep `dart_ytmusic_api` **pure Dart** (no Flutter dependency, no codegen).

## Choose a Workflow Mode

### Mode A — Routine Health Check & Drift Audit

1. Run offline baseline checks:
   ```bash
   dart analyze
   dart test
   ```
2. Check live `ytcfg` drift (prints presence/lengths only, never secret values):
   ```bash
   dart run tool/dump_raw.dart config
   ```
   Compare live `INNERTUBE_CLIENT_VERSION` against the fallback in `lib/yt_music.dart` and watch for any `"not optimized for your browser"` warning.
3. Run local-only live smoke tests:
   ```bash
   YTM_LIVE_TESTS=1 dart test -t live
   ```
   - Include `YTM_COOKIES` only if the user explicitly provides cookies or `tool/.cookies` exists.
   - **Never** set `YTM_LIVE_MUTATIONS=1` unless the user explicitly asks to run the private playlist CRUD round-trip.
4. Sample key live feeds with `--inspect` to detect schema drift or newly introduced tokens:
   ```bash
   dart run tool/dump_raw.dart home --inspect
   dart run tool/dump_raw.dart charts --inspect
   dart run tool/dump_raw.dart moods --inspect
   dart run tool/dump_raw.dart new-releases --inspect
   dart run tool/dump_raw.dart timed-lyrics <videoId> --inspect
   ```
5. Present a concise **Maintenance Report**:
   - **Offline status**: `dart analyze` + `dart test` summary.
   - **Live smoke status**: guest (and signed-in if executed) pass/fail details.
   - **Config / UA drift**: live vs fallback `INNERTUBE_CLIENT_VERSION`, `androidClientVersion`, browser warning if any.
   - **Unknown schema tokens**: new `*Renderer`, `MUSIC_PAGE_TYPE_*`, `MUSIC_VIDEO_TYPE_*`, `FEmusic_*` reported by `--inspect`.
   - **Recommended follow-ups**: ask before editing `lib/` unless the user already asked to fix issues found.

### Mode B — Fix a Broken API / Parser Regression

1. Look up the symptom in the **Churn & Fragility Map** in [doc/MAINTENANCE.md](../../../doc/MAINTENANCE.md).
2. Capture the failing raw response:
   ```bash
   dart run tool/dump_raw.dart <cmd> [arg] --inspect --sanitize
   ```
   (Add `--cookies-file tool/.cookies` or `--cookies-env YTM_COOKIES` for signed-in endpoints.)
3. Trim the sanitized JSON in `tool/output/*_sanitized.json` to the minimal subtree reproducing the shape and save it under `test/fixtures/`.
4. Implement the fix in dependency order:
   `lib/enums.dart` → `lib/utils/` → `lib/parsers/` → `lib/types.dart` → `lib/yt_music.dart` → `lib/dart_ytmusic_api.dart` → `tool/schema_inspector.dart`.
5. Add an offline fixture-based unit test in `test/` and run the **Verification Gate** below.

### Mode C — Discover & Port a New YouTube Music Feature

1. Replay the DevTools-captured or candidate endpoint directly:
   ```bash
   dart run tool/dump_raw.dart raw <endpoint> '<json-body>' --inspect --sanitize
   ```
   (Pass `--cookies-file tool/.cookies` or `--cookies-env YTM_COOKIES` when signed-in.)
2. Optionally cross-check upstream Innertube trackers: `sigma67/ytmusicapi`, `InnerTubeX` / `Metrolist`, and `ts-npm-ytmusic-api`.
3. Follow the same implementation order as Mode B, add offline fixture tests plus a structural check in `test/live_smoke_test.dart`, and update `README.md`, `AGENTS.md`, and `CHANGELOG.md` as needed.
4. Register any newly supported renderer, `MUSIC_PAGE_TYPE_*`, `MUSIC_VIDEO_TYPE_*`, or `FEmusic_*` ID in `tool/schema_inspector.dart`.

## Safety & Secret Hygiene

- Never print, echo, or commit cookies, `SAPISID`, `LOGIN_INFO`, `DATASYNC_ID`, `USER_SESSION_ID`, `VISITOR_DATA`, `tool/output/`, `tool/.cookies`, or real account emails/handles.
- Never run `YTM_LIVE_MUTATIONS=1` without explicit user consent.
- Always use `--sanitize` before turning a live dump into a fixture, and review `git diff test/fixtures/` before committing. (`--sanitize` intentionally keeps `frameworkUpdates` for `likeStatusEntity`.)

## Verification Gate

Before finishing any code or tooling change:

```bash
dart format lib/ test/ tool/
dart analyze
dart test
YTM_LIVE_TESTS=1 dart test -t live
dart pub publish --dry-run
```
