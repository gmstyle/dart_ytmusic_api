import 'package:dart_ytmusic_api/enums.dart';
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
        traverse(data, ["playlistEditorEndpoint"]) is Map ||
        traverse(data, ["deletePlaylistEndpoint"]) is Map;
    final hasRemoveTrackAction = _hasRemoveVideoAction(data);
    final isSystemPlaylist = isSystemPlaylistId(playlistId);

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
      isEditable:
          !isSystemPlaylist && (hasEditableHeader || hasRemoveTrackAction),
      suggestionsContinuation: extractSuggestionsContinuation(data),
      privacy: _extractPrivacy(data),
    );
  }

  static PlaylistPrivacy? _extractPrivacy(dynamic data) {
    final wire = traverseString(data, [
      'musicEditablePlaylistDetailHeaderRenderer',
      'editHeader',
      'musicPlaylistEditHeaderRenderer',
      'privacy',
    ]);
    return PlaylistPrivacy.fromWireValue(wire);
  }

  static bool _hasRemoveVideoAction(dynamic data) {
    for (final endpoint in traverseList(data, [
      "musicPlaylistShelfRenderer",
      "playlistEditEndpoint",
    ])) {
      if (endpoint is! Map) continue;
      final actions = endpoint["actions"];
      if (actions is! List) continue;
      for (final action in actions) {
        if (action is Map && action["action"] == "ACTION_REMOVE_VIDEO") {
          return true;
        }
      }
    }
    return false;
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

  /// Extracts the outer `sectionListRenderer` continuation token used by
  /// YouTube Music to load the playlist's "Suggestions" shelf.
  static String? extractSuggestionsContinuation(dynamic data) {
    final secondary = traverse(data, [
      "secondaryContents",
      "sectionListRenderer",
    ]);
    if (secondary is Map) {
      final token = _extractContainerContinuation(secondary);
      if (token != null) return token;
    }
    for (final section in traverseList(data, ["sectionListRenderer"])) {
      if (section is! Map) continue;
      final contents = section["contents"];
      final hasPlaylistShelf =
          contents is List &&
          contents.any(
            (item) =>
                item is Map && item.containsKey("musicPlaylistShelfRenderer"),
          );
      if (!hasPlaylistShelf) continue;
      final token = _extractContainerContinuation(section);
      if (token != null) return token;
    }
    return null;
  }

  /// Parses a playlist suggestions continuation response into deduplicated
  /// [VideoDetailed] items and an optional refresh/next continuation token.
  static PlaylistSuggestionsResult parseSuggestionsPage(dynamic data) {
    final rawItems = <dynamic>[];
    final shelves = <Map<dynamic, dynamic>>[];

    void collectFromList(dynamic list) {
      if (list is! List) return;
      for (final entry in list) {
        if (entry is! Map) continue;
        final itemSection = entry["itemSectionRenderer"];
        if (itemSection is Map) {
          collectFromList(itemSection["contents"]);
          continue;
        }
        final shelf = entry["musicShelfRenderer"];
        if (shelf is Map) {
          shelves.add(shelf);
          rawItems.addAll(
            traverseList(shelf, ["musicResponsiveListItemRenderer"]),
          );
          continue;
        }
        final item = entry["musicResponsiveListItemRenderer"];
        if (item is Map) {
          rawItems.add(item);
        }
      }
    }

    final sectionCont = traverse(data, [
      "continuationContents",
      "sectionListContinuation",
    ]);
    if (sectionCont is Map) {
      collectFromList(sectionCont["contents"]);
    }

    final shelfCont = traverse(data, [
      "continuationContents",
      "musicShelfContinuation",
    ]);
    if (shelfCont is Map) {
      shelves.add(shelfCont);
      rawItems.addAll(
        traverseList(shelfCont, ["musicResponsiveListItemRenderer"]),
      );
    }

    final actions = traverseList(data, ["onResponseReceivedActions"]);
    for (final action in actions) {
      if (action is! Map) continue;
      final append = action["appendContinuationItemsAction"];
      if (append is Map) {
        collectFromList(append["continuationItems"]);
      }
      final reload = action["reloadContinuationItemsCommand"];
      if (reload is Map) {
        collectFromList(reload["continuationItems"]);
      }
    }

    final seenIds = <String>{};
    final tracks = <VideoDetailed>[];
    for (final raw in rawItems) {
      final parsed = VideoParser.parsePlaylistVideo(raw);
      if (parsed == null || parsed.videoId.isEmpty) continue;
      if (seenIds.add(parsed.videoId)) {
        tracks.add(parsed);
      }
    }

    final continuation = _extractSuggestionsRefreshToken(
      shelves: shelves,
      sectionCont: sectionCont,
      actions: actions,
    );

    return PlaylistSuggestionsResult(
      tracks: tracks,
      continuation: continuation,
    );
  }

  static String? _extractSuggestionsRefreshToken({
    required List<Map<dynamic, dynamic>> shelves,
    required dynamic sectionCont,
    required List<dynamic> actions,
  }) {
    // 1. Prefer reloadContinuationData on musicShelfRenderer / musicShelfContinuation.
    for (final shelf in shelves) {
      final reload = _extractReloadContinuation(shelf);
      if (reload != null) return reload;
    }
    // 2. Explicit "Refresh" button endpoint on musicShelfRenderer.
    for (final shelf in shelves) {
      final bottomBtnToken = traverseString(shelf, [
        "bottomButton",
        "buttonRenderer",
        "command",
        "continuationCommand",
        "token",
      ]);
      if (bottomBtnToken != null && bottomBtnToken.isNotEmpty) {
        return bottomBtnToken;
      }
      final bottomEndpointToken = traverseString(shelf, [
        "bottomEndpoint",
        "continuationEndpoint",
        "continuationCommand",
        "token",
      ]);
      if (bottomEndpointToken != null && bottomEndpointToken.isNotEmpty) {
        return bottomEndpointToken;
      }
    }
    // 3. nextContinuationData / continuationItemRenderer on shelves or section.
    for (final shelf in shelves) {
      final next = _extractContainerContinuation(shelf);
      if (next != null) return next;
    }
    final sectionNext = _extractContainerContinuation(sectionCont);
    if (sectionNext != null) return sectionNext;
    // 4. Fallback reloadContinuationData on sectionListContinuation or action items.
    final sectionReload = _extractReloadContinuation(sectionCont);
    if (sectionReload != null) return sectionReload;
    for (final action in actions) {
      if (action is! Map) continue;
      final items =
          (action["reloadContinuationItemsCommand"]
              as Map?)?["continuationItems"] ??
          (action["appendContinuationItemsAction"]
              as Map?)?["continuationItems"];
      final token = _extractContainerContinuation({"contents": items});
      if (token != null) return token;
    }
    return null;
  }

  static String? _extractReloadContinuation(dynamic container) {
    if (container is! Map) return null;
    for (final reload in traverseList(container["continuations"], [
      "reloadContinuationData",
    ])) {
      if (reload is Map) {
        final token = reload["continuation"];
        if (token is String && token.isNotEmpty) return token;
      }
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
    if (descriptionShelf.isNotEmpty) {
      final runs =
          descriptionShelf.first['description']?['runs'] as List<dynamic>?;
      if (runs != null) {
        final text = runs.map((r) => r['text']?.toString() ?? '').join();
        if (text.isNotEmpty) return text;
      }
    }
    final editRuns = traverseList(data, [
      'musicEditablePlaylistDetailHeaderRenderer',
      'editHeader',
      'musicPlaylistEditHeaderRenderer',
      'description',
      'runs',
    ]);
    if (editRuns.isEmpty) return null;
    final joined = editRuns
        .map((r) => r is Map ? r['text']?.toString() ?? '' : '')
        .join();
    return joined.isEmpty ? null : joined;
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

  static List<dynamic> _secondFlexColumnRuns(
    dynamic item,
    List<dynamic> columns,
  ) {
    if (item is Map) {
      final flexColumns = item['flexColumns'];
      if (flexColumns is List && flexColumns.length > 1) {
        final column = flexColumns[1];
        if (column is Map) {
          final renderer = column['musicResponsiveListItemFlexColumnRenderer'];
          if (renderer is Map) {
            final text = renderer['text'];
            if (text is Map && text['runs'] is List) {
              return text['runs'] as List<dynamic>;
            }
          }
        }
      }
    }
    return columns.length > 1 ? columns.sublist(1) : const <dynamic>[];
  }

  static ArtistBasic? _creatorFallback(dynamic item, List<dynamic> columns) {
    final runs = _secondFlexColumnRuns(item, columns);
    for (final run in runs) {
      if (run is! Map) continue;
      final text = run['text']?.toString().trim() ?? '';
      if (text.isEmpty || text == '•' || text == '·') continue;
      final lower = text.toLowerCase();
      if (lower == 'playlist' || lower == 'playlists') continue;
      final artistId = traverseString(run, [
        'navigationEndpoint',
        'browseEndpoint',
        'browseId',
      ]);
      return ArtistBasic(name: text, artistId: artistId);
    }
    return null;
  }

  static PlaylistDetailed parseSearchResult(dynamic item) {
    final columns = traverseList(item, [
      "flexColumns",
      "runs",
    ]).expand((e) => e is List ? e : [e]).toList();

    final title = columns[0];
    final parsedArtists = parseArtistRuns(columns);
    final fallbackArtist = parsedArtists.isEmpty
        ? _creatorFallback(item, columns)
        : null;
    final artists = parsedArtists.isNotEmpty
        ? parsedArtists
        : [
            fallbackArtist ??
                ArtistBasic(
                  name:
                      traverseString(columns.length > 3 ? columns[3] : null, [
                        "text",
                      ]) ??
                      '',
                  artistId: traverseString(
                    columns.length > 3 ? columns[3] : null,
                    ["browseId"],
                  ),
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
