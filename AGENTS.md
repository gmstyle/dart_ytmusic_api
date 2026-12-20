# dart_ytmusic_api

Unofficial YouTube Music Innertube client. **Pure Dart package** — `example/` is a separate Flutter app; do not add a Flutter dependency to this package. SDK and dependency versions live in `pubspec.yaml`. No codegen (`freezed`, `json_serializable`, `build_runner`).

`lib/` is the source of truth. For maintenance, live smoke testing, and API discovery, see `doc/MAINTENANCE.md`.

## Verify

| Command | When |
|---|---|
| `dart pub get` | After dependency changes |
| `dart analyze` | After every `lib/` change (`package:lints/recommended.yaml`) |
| `dart fix --apply` | Mechanical lint fixes only |
| `dart test` | Parser and util logic. Coverage is fixture-based, not live API (skips `@Tags(['live'])`) |
| `YTM_LIVE_TESTS=1 dart test -t live` | Local-only opt-in live YouTube Music smoke tests (`test/live_smoke_test.dart`). Add `YTM_COOKIES` for read-only auth checks and `YTM_LIVE_MUTATIONS=1` for private playlist CRUD round-trip |
| `dart pub publish --dry-run` | Before a publish |

CI publishes on tags `v[0-9]+.[0-9]+.[0-9]+*` (`.github/workflows/publish.yml`).

Capture and inspect a live payload with `dart run tool/dump_raw.dart <endpoint> [arg] [--cookies-env VAR | --cookies-file PATH] [--inspect] [--sanitize]` (writes `tool/output/`). Use `config` to inspect live `ytcfg` drift and `raw <endpoint> '<json-body>'` to explore arbitrary Innertube endpoints. Sanitize dumps before committing them as test fixtures; never commit secrets or cookies. See `doc/MAINTENANCE.md` for the full procedure.

## Where a change goes

1. **HTTP** only through `YTMusic.constructRequest` in `lib/yt_music.dart`. It always POSTs `https://music.youtube.com/youtubei/{version}/{endpoint}`. Call `await initialize()` first (`hasInitialized` skips a second init). Pass `ytMusicHomeRawHtml` (see `page.html`) to skip the homepage fetch.
2. **Parse** in a static class under `lib/parsers/`. Walk JSON with `traverse` / `traverseList` / `traverseString` (`lib/utils/traverse.dart`). The last key is a dead end: it is returned, not recursed into. `traverseList` always returns a `List`.
3. **Types** go in `lib/types.dart` with a `fromMap` constructor. Search rows implement `SearchResult`. Credited people are `List<ArtistBasic>` via the `HasArtists` mixin — fill the list with `parseArtistRuns` (`lib/utils/artists.dart`). The singular `artist` getter is deprecated and returns the first credit.
4. **Export** any new library from `lib/dart_ytmusic_api.dart`. In-package imports use `package:dart_ytmusic_api/...`.
5. **Search labels** are registered in `SearchParser.parse`. Unknown labels and unresolvable ids return `null`; callers drop nulls. Do not throw for a missing field — use `?` / `??` / empty defaults. The exception is an invalid video id (`^[a-zA-Z0-9_-]{11}$`), which throws before the network call.
6. **User-visible behavior** gets a `CHANGELOG.md` entry.

New comments in English.

## Invariants

- **Config** is scraped from `ytcfg.set({...})` in the homepage HTML, with hardcoded fallbacks. `SOCS=CAI` is set in `initialize()` to skip the Google consent gate. Large bodies are decoded with `Isolate.run`.
- **Authenticated sessions** send `Authorization: SAPISIDHASH` (plus `SAPISID1PHASH` / `SAPISID3PHASH`, with `_u` when `USER_SESSION_ID` is present in `ytcfg`), `X-Youtube-Bootstrap-Logged-In: true`, `X-Goog-AuthUser` / `X-Goog-PageId`, and `context.user.onBehalfOfUser` (from `DATASYNC_ID`). `applyAuthCookies` mirrors session cookies across `www`, `music`, and `m.youtube.com` and forces `SOCS=CAI`. `getAccountInfo` parses `activeAccountHeaderRenderer` from `account/account_menu` into `AccountInfo`.
- **`getTimedLyrics`** overrides the client with `androidClientName` / `androidClientVersion` (`lib/enums.dart`). A malformed body returns `null`.
- **Browse id prefixes are idempotent.** Strip then re-add: playlists `VL`, podcasts `MPSP`, episodes `MPED`, track credits `MPTC` (channel subscriptions also strip `MPLA`). `RDAMVM…` song radios have no browse shelf — load them with `getWatchPlaylist`, not `browse`.
- **`getPlaylist` / `getPodcast`** default `limit` is 100 and follow continuations (`extractShelfContinuation` scopes playlist continuations to `musicPlaylistShelfRenderer` so outer suggestion shelves are ignored). `getPlaylistVideos` is the uncapped track list.
- **Continuations are not one shape.** Search and playlist shelves: `continuation` may be a `String` or a `List` (take the first string). Artist album/single grids: `longestContinuationToken` (longest string; ignore maps) and `shouldFollowContinuationToken` (stop on empty or repeated token), capped at 10 pages, deduped by `albumId`.
- **Greyed-out rows** (`MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT` → `isPlayable: false`) still have a title, but often lack `musicVideoType` and artist browse endpoints. Playlist rows keep `playlistItemData.videoId` and optional `setVideoId`. Unavailable album tracks are resolved with `resolvePlayableVideoId` (watch-page `rel=canonical`); the playable id replaces `videoId`, the catalog id goes to `originalVideoId`.
- **Explicit badge & song rating** come from `/next`: `hasExplicitBadge` (`badges`, `subtitleBadges`, or `subtitleBadge`) and `parseLikeStatus` (`likeButtonRenderer` / `likeStatusEntity` → `SongFull.likeStatus`). `getSong` / `getVideo` read credits and explicit/rating info from `/next` because `/player` does not expose them. Album/playlist `isSaved` uses `parseHeaderSavedState`.
- **Library browsing & mutations** use `LibraryParser` (`getLibraryPage`, `getAddToPlaylistTargets`) and `_requireMutationSucceeded` for playlist CRUD (`createPlaylist`, `addVideosToPlaylist`, `removeVideoFromPlaylist`, `renamePlaylist`, `deletePlaylist`), while `rateSong` / `ratePlaylist` / `setArtistSubscription` post to `like/*` and `subscription/*`.
- **`ArtistFull.radioId`** (`RDEM…`) and **`shuffleId`** (`RDAO…`) come from the header Start radio / Shuffle buttons.
- **`getMoodPlaylists`** 404s on stale `params`; load them from `getMoodCategories`. `getCharts` country defaults to `ZZ`.
- **`Parser.parseDuration`** extracts `H:MM:SS` or `MM:SS` from strings that also contain other metadata. It returns seconds, or `null`.

## Files

| File | Touch when |
|---|---|
| `lib/yt_music.dart` | Public methods, request body, pagination |
| `lib/types.dart` | Models |
| `lib/enums.dart` | `PageType`, browse ids (`FEmusic_*`), search `params`, `LikeStatus`, `PlaylistPrivacy`, Android client |
| `lib/dart_ytmusic_api.dart` | Public exports |
| `lib/parsers/library_parser.dart` | Signed-in library pages, chips/sorts, `PlaylistAddTarget` parsing |
| `lib/parsers/credits_parser.dart` | Track credits dialog (`MPTC<videoId>` / `MUSIC_PAGE_TYPE_TRACK_CREDITS`) |
| `lib/parsers/search_parser.dart` | Search type routing (`Song`, `Video`, `Artist`, `EP`, `Single`, `Album`, `Playlist`, `Podcast(s)`, `Episode(s)`, `Profile`, plus podcast/profile `pageType` fallbacks) |
| `lib/parsers/parser.dart` | Duration, counts, home-section item routing |
| `lib/utils/filters.dart` | `isTitle` / `isArtist` / `isAlbum` / `isDuration` / grey-out / explicit / `parseHeaderSavedState` / `parseLikeStatus` |
| `lib/utils/artists.dart` | Collaboration credits from `runs` |
| `lib/utils/continuation_token.dart` | Next-page token selection |
| `lib/utils/playable_video_id.dart` | Canonical redirect id |
| `lib/utils/auth_cookies.dart` | Session cookie mirroring, filtering, login detection, and logout cleanup |
| `lib/utils/sapisid.dart` | `SAPISIDHASH` `Authorization` header generation |
| `page.html` | Offline `initialize` fixture |
