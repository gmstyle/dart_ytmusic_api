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

  /// Parses a general search response into an optional hero top result card
  /// (`musicCardShelfRenderer`) plus regular result rows.
  static SearchResults parseSearchResults(dynamic data, {int limit = 20}) {
    final cards = traverseList(data, ['musicCardShelfRenderer']);
    final topCard = cards.isNotEmpty ? cards.first : null;
    final topResult = parseTopResult(topCard);

    final cardRows = <dynamic>{};
    for (final card in cards) {
      cardRows.addAll(traverseList(card, ['musicResponsiveListItemRenderer']));
    }

    final results = traverseList(data, ['musicResponsiveListItemRenderer'])
        .where((item) => !cardRows.contains(item))
        .map((item) {
          try {
            return parse(item);
          } catch (_) {
            return null;
          }
        })
        .whereType<SearchResult>()
        .take(limit)
        .toList();

    return SearchResults(topResult: topResult, results: results);
  }

  /// Parses a `musicCardShelfRenderer` top result card.
  static SearchTopResult? parseTopResult(dynamic card) {
    if (card is! Map) return null;
    final synthetic = _cardAsSearchRow(card);
    if (synthetic == null) return null;

    SearchResult? result;
    try {
      result = parse(synthetic);
    } catch (_) {
      result = null;
    }
    if (result == null) return null;

    final items = <SearchResult>[];
    final contents = card['contents'];
    if (contents is List) {
      for (final entry in contents) {
        if (entry is! Map) continue;
        final row = entry['musicResponsiveListItemRenderer'];
        if (row is! Map) continue;
        try {
          final parsed = parse(row);
          if (parsed != null) items.add(parsed);
        } catch (_) {
          // Skip malformed card rows without dropping the rest.
        }
      }
    }

    final subtitle = _joinRuns(card['subtitle']).trim();
    return SearchTopResult(
      result: result,
      subtitle: subtitle.isEmpty ? null : subtitle,
      items: items,
    );
  }

  static Map<String, dynamic> _cardTextColumn(dynamic node) {
    if (node is Map) {
      if (node['runs'] is List) return Map<String, dynamic>.from(node);
      final simple = node['simpleText'];
      if (simple is String) {
        return {
          'runs': [
            {'text': simple},
          ],
        };
      }
    } else if (node is String) {
      return {
        'runs': [
          {'text': node},
        ],
      };
    }
    return {'runs': <dynamic>[]};
  }

  /// Narrows `musicCardShelfRenderer` to the `flexColumns` row shape consumed
  /// by [parse].
  static Map<String, dynamic>? _cardAsSearchRow(dynamic card) {
    if (card is! Map) return null;
    final titleRuns = card['title'] is Map ? card['title']['runs'] : null;
    if (titleRuns is! List || titleRuns.isEmpty) return null;

    final firstTitleRun = titleRuns.first;
    final titleNav =
        firstTitleRun is Map && firstTitleRun['navigationEndpoint'] is Map
        ? firstTitleRun['navigationEndpoint']
        : null;
    final nav = titleNav ?? (card['onTap'] is Map ? card['onTap'] : null);

    final titleColumn = _cardTextColumn(card['title']);
    final subtitleColumn = _cardTextColumn(card['subtitle']);
    final overlay = card['overlay'] ?? card['thumbnailOverlay'];

    final synthetic = <String, dynamic>{
      if (card['thumbnail'] != null) 'thumbnail': card['thumbnail'],
      if (nav is Map) 'navigationEndpoint': nav,
      'overlay': ?overlay,
      if (card['musicItemRendererDisplayPolicy'] != null)
        'musicItemRendererDisplayPolicy':
            card['musicItemRendererDisplayPolicy'],
      for (final key in const ['badges', 'subtitleBadges', 'subtitleBadge'])
        if (card[key] != null) key: card[key],
      'flexColumns': [
        {
          'musicResponsiveListItemFlexColumnRenderer': {'text': titleColumn},
        },
        {
          'musicResponsiveListItemFlexColumnRenderer': {'text': subtitleColumn},
        },
      ],
    };

    if (synthetic['overlay'] == null && nav is Map) {
      final browseId = traverseString(nav, ['browseEndpoint', 'browseId']);
      final playlistId =
          traverseString(nav, ['watchPlaylistEndpoint', 'playlistId']) ??
          traverseString(nav, ['watchEndpoint', 'playlistId']) ??
          (browseId != null && browseId.startsWith('VL')
              ? browseId.substring(2)
              : null);
      if (playlistId != null && playlistId.isNotEmpty) {
        synthetic['overlay'] = {'playlistId': playlistId};
      }
    }

    return synthetic;
  }

  static dynamic _titleRun(dynamic item) {
    if (item is! Map) return null;
    final flexColumns = item['flexColumns'];
    if (flexColumns is! List || flexColumns.isEmpty) return null;
    final column = flexColumns.first;
    if (column is! Map) return null;
    final renderer = column['musicResponsiveListItemFlexColumnRenderer'];
    final text = renderer is Map ? renderer['text'] : null;
    final runs = text is Map ? text['runs'] : null;
    if (runs is! List) return null;
    for (final run in runs) {
      if (run is Map && run['navigationEndpoint'] is Map) return run;
    }
    return runs.whereType<Map>().firstOrNull;
  }

  static SearchResult? _parseMusicVideoType(String? videoType, dynamic item) {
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

  static SearchResult? _parsePageType(String? pageType, dynamic item) {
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
    return null;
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

    // Localized labels (e.g. "Brano", "Artista") do not match [parsers].
    // Route from locale-independent endpoints first: menu renderers contain
    // unrelated browse endpoints (album, artist, credits) that must not decide
    // the row kind.
    final titleRun = _titleRun(item);
    final titleNav = titleRun is Map && titleRun['navigationEndpoint'] is Map
        ? titleRun['navigationEndpoint']
        : null;
    final itemNav = item is Map && item['navigationEndpoint'] is Map
        ? item['navigationEndpoint']
        : null;
    final primaryNav = titleNav ?? itemNav;

    final hasWatch = primaryNav is Map && primaryNav['watchEndpoint'] is Map;
    final videoId = item is Map
        ? traverseString(item, ['playlistItemData', 'videoId'])
        : null;
    if (hasWatch || videoId != null) {
      final videoType =
          (hasWatch
              ? traverseString(primaryNav, [
                  'watchEndpoint',
                  'watchEndpointMusicSupportedConfigs',
                  'watchEndpointMusicConfig',
                  'musicVideoType',
                ])
              : null) ??
          parseMusicVideoType(item);
      final parsedVideo = _parseMusicVideoType(videoType, item);
      if (parsedVideo != null) return parsedVideo;
      if (videoId != null) return SongParser.parseSearchResult(item);
    }

    final primaryPageType = traverseString(primaryNav, [
      "browseEndpoint",
      "browseEndpointContextSupportedConfigs",
      "browseEndpointContextMusicConfig",
      "pageType",
    ]);
    if (primaryPageType != null) {
      final parsedBrowse = _parsePageType(primaryPageType, item);
      if (parsedBrowse != null) return parsedBrowse;
    }

    final pageType = traverseString(item, [
      "navigationEndpoint",
      "browseEndpoint",
      "browseEndpointContextSupportedConfigs",
      "browseEndpointContextMusicConfig",
      "pageType",
    ]);
    final parsedPage = _parsePageType(pageType, item);
    if (parsedPage != null) return parsedPage;

    final parsedVideo = _parseMusicVideoType(parseMusicVideoType(item), item);
    if (parsedVideo != null) return parsedVideo;

    return null;
  }
}
