import 'package:dart_ytmusic_api/parsers/video_parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/artists.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

class PlaylistParser {
  static PlaylistFull parse(
    dynamic data,
    String playlistId, {
    List<VideoDetailed> tracks = const [],
  }) {
    final parsedArtists = parseArtistsFromStrapline(data);
    final artists = parsedArtists.isNotEmpty
        ? parsedArtists
        : [
            ArtistBasic(
              name:
                  traverseString(data, ["tabs", "straplineTextOne", "text"]) ??
                  '',
              artistId: traverseString(data, [
                "tabs",
                "straplineTextOne",
                "browseId",
              ]),
            ),
          ];

    final hasEditableHeader =
        traverse(data, ["musicEditablePlaylistDetailHeaderRenderer"]) is Map ||
        traverse(data, ["playlistEditorEndpoint"]) is Map;
    final hasSetVideoId = tracks.any((t) => (t.setVideoId ?? '').isNotEmpty);
    final normalizedId = playlistId.startsWith('VL')
        ? playlistId.substring(2)
        : playlistId;
    final isSystemPlaylist =
        normalizedId == 'LM' || normalizedId == 'SE' || normalizedId == 'WL';

    return PlaylistFull(
      type: "PLAYLIST",
      playlistId: playlistId,
      name: traverseString(data, ["tabs", "title", "text"]) ?? '',
      artists: artists,
      videoCount: _parseVideoCount(
        traverseList(data, ["tabs", "secondSubtitle", "text"]),
      ),
      thumbnails: traverseList(data, [
        "tabs",
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(
        traverse(data, ["musicResponsiveHeaderRenderer"]),
      ),
      description: _extractDescription(data),
      tracks: tracks,
      isSaved: parseHeaderSavedState(data),
      isEditable: !isSystemPlaylist && (hasSetVideoId || hasEditableHeader),
    );
  }

  static List<VideoDetailed> parseTracks(dynamic data) {
    return traverseList(data, [
      "musicPlaylistShelfRenderer",
      "musicResponsiveListItemRenderer",
    ]).map(VideoParser.parsePlaylistVideo).whereType<VideoDetailed>().toList();
  }

  /// Extracts a continuation token scoped strictly to `musicPlaylistShelfRenderer`
  /// so outer `sectionListRenderer` suggestion shelves are never followed.
  static String? extractShelfContinuation(dynamic data) {
    for (final shelf in traverseList(data, ["musicPlaylistShelfRenderer"])) {
      final token = _extractContainerContinuation(shelf);
      if (token != null) return token;
    }
    return null;
  }

  /// Extracts raw `musicResponsiveListItemRenderer` items and the next
  /// continuation token from a playlist shelf continuation response.
  static ({List<dynamic> items, String? continuation}) extractContinuationPage(
    dynamic data,
  ) {
    final shelfCont = traverse(data, [
      "continuationContents",
      "musicPlaylistShelfContinuation",
    ]);
    if (shelfCont is Map) {
      return (
        items: traverseList(shelfCont, ["musicResponsiveListItemRenderer"]),
        continuation: _extractContainerContinuation(shelfCont),
      );
    }

    final appended = traverseList(data, [
      "onResponseReceivedActions",
      "appendContinuationItemsAction",
      "continuationItems",
    ]);
    if (appended.isNotEmpty) {
      return (
        items: traverseList(appended, ["musicResponsiveListItemRenderer"]),
        continuation: _extractContainerContinuation({"contents": appended}),
      );
    }

    return (items: const <dynamic>[], continuation: null);
  }

  static String? _extractContainerContinuation(dynamic container) {
    if (container is! Map) return null;
    for (final next in traverseList(container["continuations"], [
      "nextContinuationData",
    ])) {
      if (next is Map) {
        final token = next["continuation"];
        if (token is String && token.isNotEmpty) return token;
      }
    }
    final contents = container["contents"];
    if (contents is List) {
      for (final item in contents) {
        if (item is! Map) continue;
        final renderer = item["continuationItemRenderer"];
        if (renderer is Map) {
          final token = traverseString(renderer, [
            "continuationEndpoint",
            "continuationCommand",
            "token",
          ]);
          if (token != null && token.isNotEmpty) return token;
        }
      }
    }
    return null;
  }

  static String? _extractDescription(dynamic data) {
    final descriptionShelf = traverseList(data, [
      "musicDescriptionShelfRenderer",
    ]);
    if (descriptionShelf.isEmpty) return null;
    final runs =
        descriptionShelf.first['description']?['runs'] as List<dynamic>?;
    if (runs == null) return null;
    return runs.map((r) => r['text']?.toString() ?? '').join();
  }

  static int _parseVideoCount(List<dynamic> runs) {
    final strings = runs.map((r) => r.toString()).toList();

    final trackKeywords = [
      'track',
      'song',
      'video',
      'brano',
      'tracc',
      'canzon',
      'titel',
      'cancion',
      'tema',
      'faix',
      'músic',
      'music',
      'titre',
      'chanson',
    ];

    // 1. Try to find a run containing track keywords
    for (final run in strings) {
      final lower = run.toLowerCase();
      if (trackKeywords.any((kw) => lower.contains(kw))) {
        final digits = RegExp(
          r'\d+',
        ).allMatches(run).map((m) => m.group(0)).join('');
        if (digits.isNotEmpty) {
          return int.tryParse(digits) ?? 0;
        }
      }
    }

    // 2. Fallback: filter out separators, views, and durations
    final durationKeywords = [
      'hour',
      'ore',
      'min',
      'sec',
      'day',
      'giorn',
      'week',
      'settiman',
      'month',
      'mes',
      'year',
      'ann',
      'stund',
      'tag',
      'woch',
      'jahr',
      'durée',
      'temps',
      'temp',
      '+',
      'over',
      'oltre',
      'mehr',
      'más',
      'plus',
      'mais',
    ];
    final viewKeywords = [
      'view',
      'visualiz',
      'aufruf',
      'reproducc',
      'vista',
      'vue',
      'exib',
    ];

    for (final run in strings) {
      final trimmed = run.trim();
      if (trimmed == '•' || trimmed.isEmpty) continue;

      final lower = trimmed.toLowerCase();
      if (viewKeywords.any((kw) => lower.contains(kw))) continue;
      if (durationKeywords.any((kw) => lower.contains(kw))) continue;

      // First remaining run that contains digits is likely the track count
      final digits = RegExp(
        r'\d+',
      ).allMatches(trimmed).map((m) => m.group(0)).join('');
      if (digits.isNotEmpty) {
        return int.tryParse(digits) ?? 0;
      }
    }

    return 0;
  }

  static PlaylistDetailed parseSearchResult(dynamic item) {
    final columns = traverseList(item, [
      "flexColumns",
      "runs",
    ]).expand((e) => e is List ? e : [e]).toList();

    final title = columns[0];
    final parsedArtists = parseArtistRuns(columns);
    final artists = parsedArtists.isNotEmpty
        ? parsedArtists
        : [
            ArtistBasic(
              name:
                  traverseString(columns.length > 3 ? columns[3] : null, [
                    "text",
                  ]) ??
                  '',
              artistId: traverseString(columns.length > 3 ? columns[3] : null, [
                "browseId",
              ]),
            ),
          ];

    return PlaylistDetailed(
      type: "PLAYLIST",
      playlistId: traverseString(item, ["overlay", "playlistId"]) ?? '',
      name: traverseString(title, ["text"]) ?? '',
      artists: artists,
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static PlaylistDetailed parseArtistFeaturedOn(
    dynamic item,
    ArtistBasic artistBasic,
  ) {
    return PlaylistDetailed(
      type: "PLAYLIST",
      playlistId:
          traverseString(item, ["navigationEndpoint", "browseId"]) ?? '',
      name: traverseString(item, ["runs", "text"]) ?? '',
      artists: artistsOrFallback(parseArtistsFromSubtitle(item), artistBasic),
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static PlaylistDetailed parseHomeSection(dynamic item) {
    final parsedArtists = parseArtistsFromSubtitle(item);
    final fallback = traverse(item, ["subtitle", "runs"]);
    final artists = parsedArtists.isNotEmpty
        ? parsedArtists
        : [
            ArtistBasic(
              name: traverseString(fallback, ["text"]) ?? '',
              artistId: traverseString(fallback, ["browseId"]),
            ),
          ];
    final watchPlaylistId = traverseString(item, [
      "watchPlaylistEndpoint",
      "playlistId",
    ]);
    final browseId = traverseString(item, [
      "navigationEndpoint",
      "browseEndpoint",
      "browseId",
    ]);
    final navPlaylistId = traverseString(item, [
      "navigationEndpoint",
      "playlistId",
    ]);

    var playlistId = watchPlaylistId ?? navPlaylistId ?? '';
    if (playlistId.isEmpty && browseId != null) {
      playlistId = browseId.startsWith('VL') ? browseId.substring(2) : browseId;
    } else if (playlistId.startsWith('VL')) {
      playlistId = playlistId.substring(2);
    }

    return PlaylistDetailed(
      type: "PLAYLIST",
      playlistId: playlistId,
      name: traverseString(item, ["runs", "text"]) ?? '',
      artists: artists,
      thumbnails:
          traverseList(item, [
                "thumbnailRenderer",
                "musicThumbnailRenderer",
                "thumbnail",
                "thumbnails",
              ])
              .followedBy(traverseList(item, ["thumbnails"]))
              .map((item) => ThumbnailFull.fromMap(item))
              .toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }
}
