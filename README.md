# Dart YouTube Music API

This package allows you to interact with YouTube Music data in Dart. You can search for songs, albums, artists, and playlists, retrieve detailed information, and get suggestions.

> **Note:** This package is ported from [ts-npm-ytmusic-api](https://github.com/zS1L3NT/ts-npm-ytmusic-api). Credits to the original author.

## Getting Started

### Installation

You can install the package in your Dart project using the following methods:

#### 1. Using `flutter pub` (for Flutter projects)

```bash
flutter pub add dart_ytmusic_api
```

#### 2. Using `dart pub` (for general Dart projects)

```bash
dart pub add dart_ytmusic_api
```

#### 3. Modifying `pubspec.yaml`

Add the following line to your `pubspec.yaml` file under the `dependencies` section:

```yaml
dependencies:
  dart_ytmusic_api: ^1.10.0
```

Then, run `flutter pub get` (for Flutter projects) or `dart pub get` (for general Dart projects) to install the package.

### Usage
Here's a basic example of how to use the YouTube Music API in Dart:

```dart
import 'package:dart_ytmusic_api/yt_music.dart';

void main() async {
  // Create an instance of the YouTube Music API
  final ytmusic = YTMusic();

  // Initialize the API
  await ytmusic.initialize();

  // There's how you can use a method
  final albumResults = await ytmusic.searchAlbums('query');
}
```

## API Methods

The following methods are available in the `YTMusic` class:

**Initialization**

- `initialize({cookies, gl, hl, ytMusicHomeRawHtml})`: Initializes the API with the provided cookies, geolocation, language, or pre-fetched HTML (reset `hasInitialized = false` before calling again to reload config after changing session cookies).

**Account & Authentication**

- `getAccountInfo()`: Queries `account/account_menu` and returns the signed-in `AccountInfo` (`name`, `email`, `channelHandle`, `photoUrl`), or `null` when guest.
- `applyAuthCookies(cookieJar, cookies)` / `clearAuthCookies(cookieJar)` / `isSignedIn(cookieJar)`: Cookie-jar helpers for applying, clearing, and checking a YouTube Music session across `www.youtube.com`, `music.youtube.com`, and `m.youtube.com` (forcing `SOCS=CAI` so consent stubs do not block streams).
- `filterYoutubeSessionCookies(cookies)` / `jarHasLoginInfo(cookieMap)`: Filters WebView cookie exports down to YouTube session cookies and checks whether `LOGIN_INFO` is present.
- `authorizationHeader(cookies, origin, {userSessionId})`: Builds the multi-hash `SAPISIDHASH` `Authorization` header for authenticated InnerTube calls.

**Search**

- `getSearchSuggestions(query: String)`: Retrieves search suggestions for a given query.
- `getRichSearchSuggestions(query: String)`: Retrieves both text query suggestions and rich catalog items (artists, songs, videos, albums, playlists) in a `SearchSuggestionsResult`.
- `search(query: String, {limit})`: Performs a general search for music with the given query.
- `searchWithTopResult(query: String, {limit})`: General search returning the optional hero top result card (`musicCardShelfRenderer`) and regular rows as `SearchResults`.
- `searchSongs(query: String, {limit})`: Performs a search specifically for songs.
- `searchVideos(query: String, {limit})`: Performs a search specifically for videos.
- `searchArtists(query: String, {limit})`: Performs a search specifically for artists.
- `searchAlbums(query: String, {limit})`: Performs a search specifically for albums.
- `searchPlaylists(query: String, {limit})`: Performs a search specifically for playlists.
- `searchCommunityPlaylists(query: String, {limit})`: Performs a search filtered to Community playlists.
- `searchFeaturedPlaylists(query: String, {limit})`: Performs a search filtered to Featured playlists.
- `searchPodcasts(query: String, {limit})`: Performs a search specifically for podcasts.
- `searchEpisodes(query: String, {limit})`: Performs a search specifically for podcast episodes.
- `searchProfiles(query: String, {limit})`: Performs a search specifically for user profiles.

**Retrieve Details**

- `getSong(videoId: String)`: Retrieves detailed information about a song given its video ID.
- `getVideo(videoId: String)`: Retrieves detailed information about a video given its video ID.
- `getLyrics(videoId: String)`: Retrieves the lyrics of a song given its video ID.
- `getTimedLyrics(String videoId)`: Retrieves the timed lyrics (lyrics synchronized with audio playback times) for a song given its video ID.
- `getSongCredits(String videoId)`: Retrieves track credits (`MUSIC_PAGE_TYPE_TRACK_CREDITS` / `MPTC<videoId>`) such as performer, writers, producers, and label/provider when available.
- `getUpNexts(String videoId)`: Retrieves a list of suggested up next songs for a given video ID.
- `getWatchPlaylist({videoId, playlistId, radio, shuffle})`: Retrieves the watch queue playlist.
- `getSongRelated(String browseId)`: Retrieves related content for a track.
- `getArtist(artistId: String)`: Retrieves detailed information about an artist given its artist ID.
- `getAlbum(albumId: String)`: Retrieves detailed information about an album given its album ID. Greyed-out tracks are resolved via watch-page canonical redirects when available.
- `resolvePlayableVideoId(videoId: String)`: Returns the YouTube Music canonical replacement id when [videoId] redirects, otherwise `null`.
- `getPlaylist(playlistId: String, {limit})`: Playlist metadata plus tracks (default limit 100).
- `getPlaylistVideos(playlistId: String)`: Full track list for a playlist.
- `getAlbumBrowseId(audioPlaylistId: String)`: Resolves an album audio playlist id (`OLAK5uy_…`) to its browse id (`MPREb_…`).
- `getPodcast(playlistId: String, {limit})`: Podcast show metadata and episodes (`MPSP…` / `PL…`).
- `getEpisode(videoId: String)`: Single episode page (`MPED…` / video id).
- `getUser(channelId: String)`: Retrieves a non-artist user channel (videos and playlists).
- `getUserPlaylists(channelId: String, params: String)`: Full playlist list for a user (`params` from `UserFull.playlistsParams`).
- `getUserVideos(channelId: String, params: String)`: Full video list for a user (`params` from `UserFull.videosParams`).

**Artist Methods**

- `getArtistSongs(artistId: String)`: Retrieves a list of songs by a specific artist.
- `getArtistAlbums(artistId: String)`: Retrieves a list of albums by a specific artist.
- `getArtistSingles(artistId: String)`: Retrieves a list of singles by a specific artist.
- `getArtistVideos(artistId: String)`: Retrieves a list of videos by a specific artist.

**Playlist Methods**

- `getPlaylistVideos(playlistId: String)`: Full track list (all pages) for a playlist.

**Home Section**

- `getHome({params?, browseId?})`: Retrieves the home page with mood chips and sections.
- `getExplore()`: Retrieves the Explore hub (`FEmusic_explore`) with `newReleases`, `newVideos`, `trending` (plus `trendingTitle` / `trendingPlaylistId`), and `moods` in a single request (`ExploreResult`).
- `getHomeSections()`: Deprecated — use `getHome()`.

**Explore**

- `getMoodCategories()`: Moods & Genres category tree.
- `getMoodPlaylists(params)`: Playlists for a mood category.
- `getCharts({country})`: Chart video playlists and top artists.
- `getNewReleases()`: Latest albums/singles and music videos.

**Watch**

- `getWatchPlaylist({videoId?, playlistId?, radio?, shuffle?, params?})`: Full watch queue with lyrics/related browse ids and optional radio/queue tuner `chips`.
- `getSongRelated(browseId)`: Related tab content for a track.

**Library & Mutations (Signed-in)**

- `getLibraryPage({browseId, params?, continuation?})`: Fetches one page of the signed-in user's YouTube Music Library (`LibraryPageResult` with `items`, `chips`, `sortOptions`, and `continuation`). Defaults to `feMusicLibraryLanding`; accepts `feMusicLikedPlaylists`, `feMusicLikedVideos`, `feMusicLikedAlbums`, `feMusicLibraryArtists`, `feMusicLibrarySubscriptions`, `feMusicLibraryPodcasts`, and `feMusicHistory`.
- `getAddToPlaylistTargets(videoId)`: Lists the signed-in user's editable playlists (`List<PlaylistAddTarget>` with `containsVideo`).
- `rateSong(videoId, status)`: Sets `LikeStatus` (`like`, `dislike`, `indifferent`) on a song.
- `ratePlaylist(playlistId, status)`: Saves (`LikeStatus.like`) or removes (`LikeStatus.indifferent`) a playlist, album (via its `playlistId`), or podcast in YouTube Music Library.
- `setArtistSubscription(channelId, {subscribed})`: Subscribes or unsubscribes from an artist channel (`MPLA…` prefix normalized automatically).
- `createPlaylist(title, {privacy, videoIds, description})`: Creates a YouTube Music playlist (`PlaylistPrivacy.public` / `unlisted` / `private`) and returns its `playlistId`.
- `addVideosToPlaylist(playlistId, videoIds)`: Appends tracks to an owned playlist.
- `removeVideoFromPlaylist(playlistId, {setVideoId, videoId?})`: Removes a track entry from an owned playlist using its `setVideoId`.
- `renamePlaylist(playlistId, title)`: Renames an owned playlist.
- `deletePlaylist(playlistId)`: Deletes an owned playlist.

## Data Fields

- **`artists`**: `List<ArtistBasic>` of credited artists on `SongDetailed`, `SongFull`, `VideoDetailed`, `VideoFull`, `AlbumDetailed`, `AlbumFull`, `PlaylistDetailed`, `PlaylistFull`, `WatchTrack` and `UpNextsDetails`. YouTube Music collaborations (e.g. ANTIDROGA → Emma & Fabri Fibra) are separate Innertube runs, each with a name and `artistId`. Use `ArtistBasic.formatNames(artists)` for the `A & B` / `A, B & C` display string. The former singular **`artist`** getter is deprecated and returns `artists.first`. `getSong` / `getVideo` resolve credits from `/next` (the `/player` endpoint only has a single channel author). Album tracks without per-row credits inherit the album header artists; greyed-out album rows still expose the plain-text artist name from the second column when no browse endpoint is present.
- **`isExplicit`**: Available on `SongDetailed`, `SongFull`, `VideoDetailed`, `VideoFull`, `AlbumDetailed`, `AlbumFull`, `PlaylistDetailed`, `PlaylistFull` and `UpNextsDetails`. Reflects YouTube Music's "Explicit" content badge. Not every context exposes this badge (e.g. some playlists don't), in which case it defaults to `false`. `getSong` / `getVideo` resolve it via `/next`.
- **`isPlayable`**: Available on `SongDetailed` and `VideoDetailed`. `false` when the list row has `MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT` (unavailable in catalog but still listed). Defaults to `true`. Album, playlist, artist song/video, search and home list parsers set it from browse data without calling `/player`. Greyed-out album/playlist rows still return title, artist text and `videoId` when present. `getAlbum` then tries YouTube Music watch-page canonical redirects for greyed-out songs and, on success, replaces `videoId`, sets `isPlayable` to `true`, and stores the catalog id in `originalVideoId`.
- **`originalVideoId`**: On `SongDetailed`, set by `getAlbum` when `videoId` was replaced by a playable redirect. Otherwise `null`.
- **`description`**: Available on `ArtistFull`, `AlbumFull` and `PlaylistFull`, containing the description text shown on the item's YouTube Music page, if any.
- **`radioId` / `shuffleId`**: On `ArtistFull`, watch-playlist ids for Start radio (`RDEM…`) and Shuffle (`RDAO…`).
- **`tracks`**: On `PlaylistFull`, loaded with `getPlaylist({limit})` (default 100). Playlist tracks expose optional **`setVideoId`** (needed by `removeVideoFromPlaylist`).
- **`likeStatus` / `isSubscribed` / `isSaved` / `isEditable`**: `SongFull.likeStatus` (`LikeStatus?`), `ArtistFull.isSubscribed` (`bool?`), `AlbumFull.isSaved` (`bool?`), `PlaylistFull.isSaved` (`bool?`), and `PlaylistFull.isEditable` (`bool`) expose signed-in user library state when returned by YouTube Music.
- **`LibraryPageResult` / `LibraryFilterChip` / `LibrarySortOption` / `PlaylistAddTarget`**: Returned by `getLibraryPage` and `getAddToPlaylistTargets` for signed-in library browsing and playlist management.
- **`AccountInfo`**: Returned by `getAccountInfo()` (and `AccountInfo.fromAccountMenu` / `fromMap` / `toMap`) with `name`, `email`, `channelHandle`, and `photoUrl`.
- **`SongCredits` / `SongCreditSection`**: Returned by `getSongCredits(videoId)` with `videoId`, `title`, `dialogTitle`, `artists`, `thumbnails`, `year`, `musicVideoType`, `description`, `sections`, and `hasCredits`. Section titles are localized by YouTube Music according to the session `hl`.
- **`SearchResults` / `SearchTopResult`**: Returned by `searchWithTopResult(query)` with the optional hero `topResult` (`result`, raw `subtitle`, and child `items`) and the regular `results` list. `SearchParser.parseSearchResults` parses raw search responses offline.
- **`ArtistFull` sections**: In addition to the merged legacy lists (`topVideos`, `featuredOn`), artist pages expose dedicated `livePerformances` and `playlistsByArtist` lists. Carousel "More" targets are available as `ArtistBrowseMore` on `albumsMore`, `singlesMore`, `videosMore`, `livePerformancesMore`, and `playlistsByArtistMore` (`title`, `browseId`, `params`, `pageType`, including `MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY`).
- **`AlbumFull.secondSubtitle` / `trackCount` / `durationSeconds`**: Parsed from the album header `secondSubtitle` (for example `19 songs • 1 hour, 17 minutes`), with `durationSeconds` normalized from the human-readable duration.
- **`SearchSuggestionsResult`**: Returned by `getRichSearchSuggestions(query)` with text `queries` (`List<String>`), rich catalog `items` (`List<SearchResult>`), and `hasItems`.
- **`WatchQueueChip` / `WatchPlaylistResult.chips`**: Radio/queue tuner chips (`All`, `Popular`, `Discover`, `Deep cuts`, …) extracted from `musicQueueRenderer.subHeaderChipCloud`. Pass `playlistId` and `params` to `getWatchPlaylist` to tune the queue.

## Testing & Maintenance

Offline fixture-based unit tests run with:

```bash
dart analyze
dart test
```

For local-only live YouTube Music smoke tests, raw Innertube inspection/discovery (`tool/dump_raw.dart`), drift checks, and the full maintenance checklist, see [doc/MAINTENANCE.md](doc/MAINTENANCE.md).

## Contributing

Contributions are welcome! Please feel free to open issues, submit pull requests, or reach out if you have any questions.

## License

This project is licensed under the GNU General Public License version 3. See the [LICENSE](LICENSE) file for details.
