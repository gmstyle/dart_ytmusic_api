import 'package:dart_ytmusic_api/parsers/album_parser.dart';
import 'package:dart_ytmusic_api/parsers/artist_parser.dart';
import 'package:dart_ytmusic_api/parsers/playlist_parser.dart';
import 'package:dart_ytmusic_api/parsers/podcast_parser.dart';
import 'package:dart_ytmusic_api/parsers/song_parser.dart';
import 'package:dart_ytmusic_api/parsers/video_parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

class SearchParser {
  static String _joinRuns(dynamic runsContainer) {
    final runs = runsContainer is Map ? runsContainer['runs'] : null;
    if (runs is! List) return '';
    final buf = StringBuffer();
    for (final run in runs) {
      if (run is Map && run['text'] is String) {
        buf.write(run['text'] as String);
      }
    }
    return buf.toString();
  }

  /// Parses a raw `music/get_search_suggestions` response into text [queries]
  /// and rich catalog [items] (artists, songs, videos, albums, playlists).
  static SearchSuggestionsResult parseSuggestions(dynamic data) {
    final queries = <String>[];
    final seenQueries = <String>{};
    final items = <SearchResult>[];

    final sections = data is Map ? data['contents'] : null;
    if (sections is! List) {
      return const SearchSuggestionsResult();
    }

    for (final section in sections) {
      final sectionRenderer = section is Map
          ? section['searchSuggestionsSectionRenderer']
          : null;
      final contents = sectionRenderer is Map
          ? sectionRenderer['contents']
          : null;
      if (contents is! List) continue;

      for (final entry in contents) {
        if (entry is! Map) continue;

        final queryRenderer = entry['searchSuggestionRenderer'];
        if (queryRenderer is Map) {
          final query =
              traverseString(queryRenderer, [
                'navigationEndpoint',
                'searchEndpoint',
                'query',
              ])?.trim() ??
              _joinRuns(queryRenderer['suggestion']).trim();
          if (query.isNotEmpty && seenQueries.add(query)) {
            queries.add(query);
          }
          continue;
        }

        final itemRenderer = entry['musicResponsiveListItemRenderer'];
        if (itemRenderer is Map) {
          try {
            final parsed = parse(itemRenderer);
            if (parsed != null) items.add(parsed);
          } catch (_) {
            // Skip malformed suggestion rows without dropping the rest.
          }
        }
      }
    }

    return SearchSuggestionsResult(queries: queries, items: items);
  }

  static SearchResult? parse(dynamic item) {
    final flexColumns = traverseList(item, ["flexColumns"]);
    if (flexColumns.length < 2) return null;
    final type =
        traverseList(flexColumns[1], ["runs", "text"]).firstOrNull as String?;

    final parsers = <String, SearchResult Function(dynamic)>{
      "Song": SongParser.parseSearchResult,
      "Video": VideoParser.parseSearchResult,
      "Artist": ArtistParser.parseSearchResult,
      "EP": AlbumParser.parseSearchResult,
      "Single": AlbumParser.parseSearchResult,
      "Album": AlbumParser.parseSearchResult,
      "Playlist": PlaylistParser.parseSearchResult,
      "Podcast": PodcastParser.parseSearchResult,
      "Podcasts": PodcastParser.parseSearchResult,
      "Episode": PodcastParser.parseEpisodeSearchResult,
      "Episodes": PodcastParser.parseEpisodeSearchResult,
      "Profile": PodcastParser.parseProfileSearchResult,
    };

    if (parsers.containsKey(type)) {
      return parsers[type]!(item);
    }

    final pageType = traverseString(item, [
      "navigationEndpoint",
      "browseEndpoint",
      "browseEndpointContextSupportedConfigs",
      "browseEndpointContextMusicConfig",
      "pageType",
    ]);
    switch (pageType) {
      case 'MUSIC_PAGE_TYPE_ARTIST':
        return ArtistParser.parseSearchResult(item);
      case 'MUSIC_PAGE_TYPE_ALBUM':
        return AlbumParser.parseSearchResult(item);
      case 'MUSIC_PAGE_TYPE_PLAYLIST':
        return PlaylistParser.parseSearchResult(item);
      case 'MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE':
        return PodcastParser.parseSearchResult(item);
      case 'MUSIC_PAGE_TYPE_USER_CHANNEL':
        return PodcastParser.parseProfileSearchResult(item);
    }

    final videoType = parseMusicVideoType(item);
    switch (videoType) {
      case 'MUSIC_VIDEO_TYPE_ATV':
        return SongParser.parseSearchResult(item);
      case 'MUSIC_VIDEO_TYPE_OMV':
      case 'MUSIC_VIDEO_TYPE_UGC':
      case 'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC':
        return VideoParser.parseSearchResult(item);
      case 'MUSIC_VIDEO_TYPE_PODCAST_EPISODE':
        return PodcastParser.parseEpisodeSearchResult(item);
    }

    return null;
  }
}
