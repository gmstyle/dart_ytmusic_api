## 1.11.1

**Fixes**
- Omitted `params` from `subscription/unsubscribe` requests in `YTMusic.setArtistSubscription` to match real YouTube Music `unsubscribeEndpoint` payloads (and documented passing `ArtistFull.channelId` for Official Artist Channels).
- Updated `ArtistParser.parse` to fall back to `subscribeEndpoint.channelIds` and `unsubscribeEndpoint.channelIds` when `subscribeButtonRenderer.channelId` is absent.

## 1.11.0

**New Features**
- Added Explore hub support (`YTMusic.getExplore`, `ExploreParser.parseExplore`, `ExploreResult`, and `feMusicExplore`) returning `newReleases`, `newVideos`, `trending` (with `trendingTitle` and `trendingPlaylistId`), and `moods` from `FEmusic_explore` in a single request.
- Added rich search suggestions (`YTMusic.getRichSearchSuggestions`, `SearchParser.parseSuggestions`, and `SearchSuggestionsResult`) returning both text queries and clickable catalog entities (artists, songs, videos, albums, playlists).
- Added advanced playlist editing: `YTMusic.editPlaylist` (batching title, description, and privacy updates in a single `browse/edit_playlist` call; `renamePlaylist` now delegates to it) and `YTMusic.movePlaylistVideo` (`ACTION_MOVE_VIDEO_BEFORE`, moving before a successor or to the end when `beforeSetVideoId` is omitted).
- Exposed `PlaylistFull.privacy` (`PlaylistPrivacy?`) parsed from `musicEditablePlaylistDetailHeaderRenderer.editHeader.musicPlaylistEditHeaderRenderer.privacy`, along with `PlaylistPrivacy.fromWireValue`.
- Added remote history removal: `SongDetailed.feedbackToken` (extracted strictly from `REMOVE_FROM_HISTORY` menu items on `FEmusic_history`) and `YTMusic.removeHistoryItem` posting to `feedback`.
- Added watch queue / radio tuner chips (`WatchQueueChip`, `WatchPlaylistResult.chips`, `WatchParser.parseQueueChips`, and optional `params` on `YTMusic.getWatchPlaylist`).
- Added track credits support (`YTMusic.getSongCredits`, `CreditsParser`, `SongCredits`, `SongCreditSection`, and `trackCreditsBrowsePrefix` for `MUSIC_PAGE_TYPE_TRACK_CREDITS` / `MPTC<videoId>`).
- Added search top result support (`YTMusic.searchWithTopResult`, `SearchParser.parseSearchResults`, `SearchTopResult`, and `SearchResults`) plus Community and Featured playlist filters (`searchCommunityPlaylists`, `searchFeaturedPlaylists`, `searchParamsCommunityPlaylists`, `searchParamsFeaturedPlaylists`).
- Added artist page sections and discography links: `ArtistFull.livePerformances`, `playlistsByArtist`, and carousel `More` targets (`albumsMore`, `singlesMore`, `videosMore`, `livePerformancesMore`, `playlistsByArtistMore`) via `ArtistBrowseMore` and `MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY`.
- Added album header metadata: `AlbumFull.secondSubtitle`, `trackCount`, and `durationSeconds` from `musicResponsiveHeaderRenderer.secondSubtitle`, with localized duration parsing across common languages.

**Fixes**
- Fixed localized search rows (for example Italian `Brano` / `Artista`) being misclassified from menu browse endpoints; row kind is now resolved from locale-independent title and play endpoints first.
- Fixed `YTMusic.getHome` on artist browse "More" pages (discography, playlists, videos): parse `gridRenderer` shelves, tolerate chips without browse params, and follow only section-list continuations instead of unrelated nested reload tokens.
- Fixed artist carousel detection to classify carousels from item/renderer structure instead of localized titles, so live performances, playlists by artist, videos, singles, featured, and similar sections populate correctly for any `hl`.

## 1.10.0

**New Features**
- Added native YouTube Music playlist suggestions support (`YTMusic.getPlaylistSuggestions`, `PlaylistSuggestionsResult`, `PlaylistFull.suggestionsContinuation`, `PlaylistParser.extractSuggestionsContinuation`, and `PlaylistParser.parseSuggestionsPage`).
- Exposed `musicVideoType` on `SongDetailed`, `VideoDetailed`, `SongFull`, `WatchTrack`, and `UpNextsDetails`, along with `parseMusicVideoType` and `isMusicVideoType` helpers.

**Fixes**
- Derive `SONG` vs `VIDEO` `type` accurately from Innertube `musicVideoType` across playlist, song, album, video, and watch-playlist parsers so audio tracks (`MUSIC_VIDEO_TYPE_ATV`) in playlists are no longer misclassified as videos.

## 1.9.7

**New Features**
- Added YouTube Music Library browsing (`YTMusic.getLibraryPage`, `LibraryParser`, `LibraryPageResult`, `LibraryFilterChip`, `LibrarySortOption`, and `feMusicLibrary*` / `feMusicLiked*` constants).
- Added library mutations: `rateSong`, `ratePlaylist`, `setArtistSubscription`, `getAddToPlaylistTargets`, `createPlaylist`, `addVideosToPlaylist`, `removeVideoFromPlaylist`, `renamePlaylist`, and `deletePlaylist`.
- Added `VideoDetailed.setVideoId`, `SongFull.likeStatus`, `ArtistFull.isSubscribed`, `AlbumFull.isSaved`, `PlaylistFull.isSaved`, `PlaylistFull.isEditable`, and `context.user.onBehalfOfUser` support for authenticated requests.

## 1.9.6

**Fixes**
- Extract `SESSION_INDEX`, `DELEGATED_SESSION_ID`, `DATASYNC_ID`, `LOGGED_IN`, and `STS` from `ytcfg` (allowing whitespace before `{`).
- Send `X-Youtube-Bootstrap-Logged-In: true`, `X-Goog-AuthUser` (from `SESSION_INDEX`), and `X-Goog-PageId` (from `DELEGATED_SESSION_ID`) only on authenticated requests, omitting `x-goog-authuser` when signed out.
- Normalize rotated session cookies to `.youtube.com` (`/`), prevent `Set-Cookie: SOCS=...` from overwriting `SOCS=CAI`, deduplicate `Cookie` headers without emitting duplicate `SOCS`, and expose `onSessionCookiesChanged` / `onSessionRevoked` (`LOGIN_INFO` wipe).
- Re-enable safe `Set-Cookie` rotation persistence on `constructRequest` responses (`usableSetCookies` continues to ignore empty / `Max-Age=0` wipes).
- Pass `contentCheckOk: true` and `racyCheckOk: true` in `getSong` and `getVideo` `/player` requests.
- Fix `X-YouTube-Utc-Offset` / `utcOffsetMinutes` sign, omit empty config headers, include `context.client.visitorData`, isolate `ANDROID_MUSIC` headers in `getTimedLyrics`, perform atomic single-flight `fetchConfig()`, recover automatically after offline startup, and retry once on HTTP 403.

## 1.9.5

**Fixes**
- Homepage and API responses persist every `Set-Cookie` via `headersSplitValues` (not a single folded header). Auth/session cookies are mirrored onto www, music, and mobile origins.
- When auth cookies are present but `USER_SESSION_ID` is still missing after the first Music homepage fetch, `fetchConfig` performs a second GET so `LOGGED_IN` / SAPISIDHASH `_u` can activate.
- Authenticated Home no longer crashes on two-row song cards without `flexColumns` (`RangeError` in `SongParser.parseSearchResult`); unparseable shelf items are skipped.
- `Set-Cookie` handling no longer applies empty/`Max-Age=0` auth cookies (which wiped `SAPISID`/`SID` and broke stream playback with "Sign in to confirm you're not a bot"). InnerTube POSTs no longer absorb `Set-Cookie`.

**New Features**
- `AccountInfo` and `YTMusic.getAccountInfo()` parse `account/account_menu` (name, email, channel handle, photo).
- `jarHasLoginInfo` detects a settled `LOGIN_INFO` cookie (needed for account menu / `LOGGED_IN`).
- `AccountInfo.toMap` / `fromMap` for caching the account card locally.
- Session mirror list includes `__Secure-1PSIDTS` / `__Secure-3PSIDTS`.
- `filterYoutubeSessionCookies` / `isYoutubeSessionCookieName` drop Google Accounts cookies from WebView exports.
- Login-exported `SOCS` values are replaced with `SOCS=CAI` (`ensureMusicConsentCookies`); otherwise Music serves the compatibility stub and streams fail with the bot check.

## 1.9.4

**New Features**
- Authenticated InnerTube POSTs send `Authorization: SAPISIDHASH` when `SAPISID` (or `__Secure-1/3PAPISID`) is in the cookie jar.
- Exported `authorizationHeader`, auth cookie helpers (`isSignedIn`, `applyAuthCookies`, `clearAuthCookies`, `parseCookieHeader`), and `USER_SESSION_ID` scrape from `ytcfg`.

## 1.9.3

**Fixes**
- Artist top songs read the play-count column (`2.3M plays`) instead of the collaboration separator (` & `) in the flattened subtitle runs.

## 1.9.2

**Fixes**
- `getArtistAlbums` / `getArtistSingles` follow discography grid continuations (up to 10 pages), dedupe by `albumId`, and fall back to the artist carousel when the "Show all" browse endpoint is missing.

## 1.9.1

**New Features**
- `getAlbum` resolves greyed-out tracks in parallel via YouTube Music watch-page `rel=canonical` redirects. Replaced uploads set `SongDetailed.videoId` to the playable id, `originalVideoId` to the catalog id, and `isPlayable` to `true`.
- Added `resolvePlayableVideoId(videoId)` and `playableVideoIdFromWatchHtml` for the same redirect lookup.

## 1.9.0

**New Features**
- Added `isPlayable` on `SongDetailed` and `VideoDetailed`, set from `MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT` on browse list rows (album, playlist, artist songs/videos, search, home). Defaults to `true`.

**Fixes**
- Album and artist song parsers keep title and artist text on greyed-out rows that lack `musicVideoType` / artist browse endpoints, instead of empty titles and album-level artist fallback.
- Playlist video parser reads `playlistItemData.videoId` so greyed-out playlist rows are kept with metadata instead of being dropped.

## 1.8.0

**New Features**
- Credited artists are now a list: `artists` (`List<ArtistBasic>`) on songs, videos, albums, playlists, watch tracks and up-next items. Collaborations such as ANTIDROGA (Emma & Fabri Fibra) keep every artist id. The singular `artist` getter is deprecated and returns the first credit. `ArtistBasic.formatNames` joins names the way YouTube Music does. `getSong` / `getVideo` read credits from `/next`.

## 1.7.1

**Fixes**
- Fixed podcast shows and episodes on home shelves via `PodcastParser.parseHomeEpisode`, `parseHomeSection`, and parser routing for `musicMultiRowListItemRenderer`.

## 1.7.0

**New Features**
- `getVideo` now populates `isExplicit` via the same `/next` call used by `getSong`.
- `ArtistFull` exposes `radioId` (`RDEM…`) and `shuffleId` (`RDAO…`) from the artist header buttons.
- `getPlaylist({limit})` returns `PlaylistFull.tracks` (default 100) with continuation support.
- Home shelves parse each item by its own page type (albums/playlists/artists/songs), so artist carousels are no longer dropped as empty contents.

## 1.6.0

**New Features**
- Added `searchPodcasts`, `searchEpisodes` and `searchProfiles`, plus `PodcastDetailed`, `EpisodeDetailed` and `ProfileDetailed` search types. Generic `search()` also recognizes podcast, episode and profile results.
- Added `getPodcast` / `getEpisode` with `PodcastFull`, `PodcastEpisode` and `EpisodeFull` (episode shelf + continuations).
- Typed search methods accept `limit` and follow Innertube continuations when a filter is set.
- Added `getNewReleases()` for the New Releases albums and music videos shelves.
- Added `getAlbumBrowseId(audioPlaylistId)` to resolve `OLAK5uy_…` audio playlist ids to `MPREb_…` album browse ids.
- Added `getUser`, `getUserPlaylists` and `getUserVideos` for non-artist channel pages.
- Added `getWatchPlaylist` and `getSongRelated`.
- Added `getArtistVideos`.
- Added `getMoodCategories`, `getMoodPlaylists` and `getCharts`.
- `getPlaylist` / `getPlaylistVideos` resolve Explore song-radio ids (`RDAMVM…`) via watch playlist so mood/genre chips return tracks, artwork, and counts.

**Fixes**
- Fixed `getArtistVideos` empty results: the artist "Show all" videos page is a playlist shelf of `musicResponsiveListItemRenderer` rows, not `musicTwoRowItemRenderer` grid cards.

## 1.5.0

**New Features**
- Added `isExplicit` field to `SongDetailed`, `SongFull`, `VideoDetailed`, `AlbumDetailed`, `AlbumFull`, `PlaylistDetailed`, `PlaylistFull` and `UpNextsDetails`, reflecting YouTube Music's "Explicit" content badge. Populated for free from data already present in `search`, `browse` (artist/album/playlist/home) and `next` responses; also added to `VideoFull` for API consistency, though it currently always evaluates to `false` since `getVideo` only calls the `/player` endpoint, which does not expose this badge.
- Added `description` field to `AlbumFull` and `PlaylistFull`, extracted from the same `musicDescriptionShelfRenderer` structure already used for `ArtistFull.description`.
- Added `tool/dump_raw.dart`, a small CLI utility to dump raw Innertube JSON responses (search/player/next/browse/home) for inspection, formalizing the previously disabled `_writeRawResponse` debug helper.

## 1.4.0

**New Features**
- Added `getHome` method with support for filter chips.
- Added `getHome` method with support for shelfId, browseId, and browseParams.

**Fixes**
- Fixed song parser to properly extract videoId.
- Fixed parsing of artist top songs.
- Fixed album pagination and song retrieval.

**Enhancements**
- Added `AlbumBasic` field to `SongFull` type.
- Added additional data to `SongDetailed`, `VideoDetailed`, and `ArtistDetailed` types.

## 1.3.6
**Fix**
- Critical API crash on non-English systems: Resolved a FormatException that prevented the application from working on operating systems with non-English locales (e.g., Portuguese, Spanish). The issue was caused by an invalid timezone format in API request headers.

**Refactor**
- Dependency Migration: Replaced the dio package with the standard http package for all network requests.

## 1.3.5

**Fix**
- Removed package versions from pubspec

## 1.3.4

**Chore**
- Removed unused `intl` dependency.

## 1.3.3

**Fix**
- Fixed `parseDuration` to handle duration strings with extra text/metadata using regex extraction.

## 1.3.2

**Fix**
- Fixed `getUpNexts` to properly parse artist ID from `longBylineText` instead of `shortBylineText`.
- Added album support to `getUpNexts` with optional `AlbumBasic` field.

## 1.3.1

**Fix**
- Fixed `getUpNexts` return type to properly match original implementation with correct data structure (artists as ArtistBasic object, duration as int in seconds, thumbnails as array).

## 1.3.0

**New Feature**
- Added `getUpNexts(String videoId)`: Retrieve suggested up next songs for a given video.

## 1.2.1

**Fix**
- Removed exit(1)

## 1.2.0

**New Feature**
- Added ytMusicHomeRawHtml property to add credentials externally

## 1.1.1

**Fixes**
- Fix exeption when timed lyrics is not found

## 1.1.0

**New Feature**
- getTimedLyrics(String videoId): New method to retrieve timed lyrics for a song. This allows developers to access lyrics synchronized with audio playback times.

## 1.0.8
**Fixes**
- Fix search method: fixed search method returns empty results.

## 1.0.7

- **Fixes**
- Some songs were not found.

## 1.0.6

**Fixes**
- Fixed song duration handler

## 1.0.5

**Fixes**
- Fixed albumParser: Fixed bad element when ids array is empty.
- Fixed artistPaser: Fixed filters to prevent return items where albumId is empty.
- Fixed songParser: Fixed duration parser.

## 1.0.4

- Fixed no songs in some albums

## 1.0.3

- Fixed album songs

## 1.0.2

- Return artist songs instead of album songs in getAlbum to increase lyrics search.

## 1.0.0

- Initial version.
