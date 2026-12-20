import 'package:dart_ytmusic_api/parsers/song_parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/artists.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

class AlbumParser {
  static AlbumFull parse(dynamic data, String albumId) {
    final albumBasic = AlbumBasic(
      albumId: albumId,
      name: traverseString(data, ["tabs", "title", "text"]) ?? '',
    );

    final artists = parseArtistsFromStrapline(data);
    final albumArtists = artists.isNotEmpty
        ? artists
        : [
            ArtistBasic(
              artistId: traverseString(data, [
                "tabs",
                "straplineTextOne",
                "browseId",
              ]),
              name:
                  traverseString(data, ["tabs", "straplineTextOne", "text"]) ??
                  '',
            ),
          ];

    final thumbnails = traverseList(data, [
      "background",
      "thumbnails",
    ]).map((item) => ThumbnailFull.fromMap(item)).toList();
    final secondSubtitle = _extractSecondSubtitle(data);

    return AlbumFull(
      name: albumBasic.name,
      type: "ALBUM",
      albumId: albumId,
      playlistId:
          traverseString(data, ["musicPlayButtonRenderer", "playlistId"]) ?? '',
      artists: albumArtists,
      year: processYear(traverseList(data, ["tabs", "subtitle", "text"]).last),
      thumbnails: thumbnails,
      songs: traverseList(data, ["musicResponsiveListItemRenderer"])
          .map(
            (item) => SongParser.parseAlbumSong(
              item,
              albumArtists,
              albumBasic,
              thumbnails,
            ),
          )
          .toList(),
      relatedReleases: _parseRelatedReleases(data),
      isExplicit: hasExplicitBadge(
        traverse(data, ["musicResponsiveHeaderRenderer"]),
      ),
      description: _extractDescription(data),
      isSaved: parseHeaderSavedState(data),
      secondSubtitle: secondSubtitle,
      trackCount: parseTrackCount(secondSubtitle),
      durationSeconds: parseSecondSubtitleDuration(secondSubtitle),
    );
  }

  static String? _extractSecondSubtitle(dynamic data) {
    for (final header in traverseList(data, [
      'musicResponsiveHeaderRenderer',
    ])) {
      if (header is! Map) continue;
      final text = parseSecondSubtitleText(header['secondSubtitle']);
      if (text != null) return text;
    }
    if (data is Map) {
      final direct = parseSecondSubtitleText(data['secondSubtitle']);
      if (direct != null) return direct;
      final header = data['header'];
      if (header is Map) {
        final nested = parseSecondSubtitleText(header['secondSubtitle']);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  /// Extracts the plain text of an album header `secondSubtitle` node.
  static String? parseSecondSubtitleText(dynamic node) {
    if (node == null) return null;
    if (node is String) {
      final trimmed = node.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (node is Map) {
      final runs = node['runs'];
      if (runs is List) {
        final text = runs
            .map((r) => r is Map ? (r['text']?.toString() ?? '') : '')
            .join()
            .trim();
        if (text.isNotEmpty) return text;
      }
      final simple = node['simpleText'];
      if (simple is String && simple.trim().isNotEmpty) return simple.trim();
    }
    return null;
  }

  /// Parses the track count from an album `secondSubtitle` such as
  /// `19 songs • 1 hour, 17 minutes`.
  static int? parseTrackCount(String? secondSubtitle) {
    if (secondSubtitle == null || secondSubtitle.trim().isEmpty) return null;
    final firstSegment = secondSubtitle.split('•').first.trim();
    final match = RegExp(r'^(\d+)').firstMatch(firstSegment);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static const List<String> _hourUnitPrefixes = [
    'h',
    'or',
    'ó',
    'st',
    'uur',
    'ure',
    'tim',
    'tunn',
    'godz',
    'час',
    'ч',
    'saat',
    'ώρ',
    'jam',
  ];

  static const List<String> _minuteUnitPrefixes = [
    'min',
    'мин',
    'men',
    'perc',
    'λεπ',
    'dak',
  ];

  static const List<String> _secondUnitPrefixes = [
    'sec',
    'seg',
    'sek',
    'san',
    'сек',
    'δευτ',
    'más',
    'det',
  ];

  static int? _durationUnitMultiplier(String unit) {
    final normalized = unit.toLowerCase();
    if (normalized == 'm') return 60;
    if (normalized == 's') return 1;
    if (_hourUnitPrefixes.any(normalized.startsWith)) return 3600;
    if (_minuteUnitPrefixes.any(normalized.startsWith)) return 60;
    if (_secondUnitPrefixes.any(normalized.startsWith)) return 1;
    return null;
  }

  /// Parses the human-readable duration from an album `secondSubtitle` such as
  /// `19 songs • 1 hour, 17 minutes` into seconds, across common locales.
  static int? parseSecondSubtitleDuration(String? secondSubtitle) {
    if (secondSubtitle == null || secondSubtitle.trim().isEmpty) return null;
    final segments = secondSubtitle.split(RegExp(r'[•·]'));
    final durationText = segments.length > 1 ? segments.last : secondSubtitle;

    final matches = RegExp(
      r'(\d+)\s*([\p{L}]+)\.?',
      unicode: true,
      caseSensitive: false,
    ).allMatches(durationText);
    var totalSeconds = 0;
    var found = false;
    for (final match in matches) {
      final value = int.tryParse(match.group(1)!);
      if (value == null) continue;
      final multiplier = _durationUnitMultiplier(match.group(2)!);
      if (multiplier == null) continue;
      totalSeconds += value * multiplier;
      found = true;
    }
    return found ? totalSeconds : null;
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

  static List<AlbumDetailed> _parseRelatedReleases(dynamic data) {
    final carousels = traverseList(data, ["musicCarouselShelfRenderer"]);
    final result = <AlbumDetailed>[];
    for (final carousel in carousels) {
      final contents = carousel['contents'];
      if (contents is! List) continue;
      for (final item in contents) {
        final renderer = item['musicTwoRowItemRenderer'];
        if (renderer != null) {
          result.add(parseRelatedRelease(renderer));
        }
      }
    }
    return result;
  }

  static AlbumDetailed parseRelatedRelease(dynamic item) {
    final subtitleRuns = traverseList(item, [
      "subtitle",
      "runs",
    ]).expand((e) => e is List ? e : [e]).toList();
    final artists = parseArtistRuns(subtitleRuns);

    final albumId =
        traverseString(item, ["navigationEndpoint", "browseId"]) ?? '';
    final playlistId =
        traverseString(item, ["watchPlaylistEndpoint", "playlistId"]) ?? '';

    return AlbumDetailed(
      type: "ALBUM",
      albumId: albumId,
      playlistId: playlistId,
      name: traverseString(item, ["title", "text"]) ?? '',
      artists: artists,
      year: null,
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static AlbumDetailed parseSearchResult(dynamic item) {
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
    final playlistId =
        traverseString(item, ["overlay", "playlistId"]) ??
        traverseString(item, ["thumbnailOverlay", "playlistId"]);

    final albumId =
        traverseString(item, [
          "navigationEndpoint",
          "browseEndpoint",
          "browseId",
        ]) ??
        traverseList(item, [
          "browseId",
        ]).whereType<String>().where((id) => id.startsWith('MP')).firstOrNull ??
        traverseList(item, ["browseId"]).whereType<String>().lastOrNull ??
        '';

    return AlbumDetailed(
      type: "ALBUM",
      albumId: albumId,
      playlistId: playlistId ?? '',
      artists: artists,
      year: processYear(columns.last?['text']),
      name: traverseString(title, ["text"]) ?? '',
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static AlbumDetailed parseArtistAlbum(dynamic item, ArtistBasic artistBasic) {
    return AlbumDetailed(
      type: "ALBUM",
      albumId:
          traverseList(item, [
            "browseId",
          ]).where((element) => element != artistBasic.artistId).firstOrNull ??
          '',
      playlistId:
          traverseString(item, ["thumbnailOverlay", "playlistId"]) ?? '',
      name: traverseString(item, ["title", "text"]) ?? '',
      artists: artistsOrFallback(parseArtistsFromSubtitle(item), artistBasic),
      year: processYear(traverseList(item, ["subtitle", "text"]).last),
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static AlbumDetailed parseArtistTopAlbum(
    dynamic item,
    ArtistBasic artistBasic,
  ) {
    return AlbumDetailed(
      type: "ALBUM",
      albumId: traverseList(item, ["browseId"]).isEmpty
          ? ''
          : traverseList(item, ["browseId"]).last,
      playlistId:
          traverseString(item, ["musicPlayButtonRenderer", "playlistId"]) ?? '',
      name: traverseString(item, ["title", "text"]) ?? '',
      artists: artistsOrFallback(parseArtistsFromSubtitle(item), artistBasic),
      year: processYear(traverseList(item, ["subtitle", "text"]).last),
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static AlbumDetailed parseHomeSection(dynamic item) {
    final artists = parseArtistsFromSubtitle(item);
    final fallback = traverse(item, ["subtitle", "runs"]);
    final parsed = artists.isNotEmpty
        ? artists
        : [
            ArtistBasic(
              name: traverseString(fallback, ["text"]) ?? '',
              artistId: traverseString(fallback, ["browseId"]) ?? '',
            ),
          ];

    return AlbumDetailed(
      type: "ALBUM",
      albumId: traverseString(item, ["title", "browseId"]) ?? '',
      playlistId:
          traverseString(item, ["thumbnailOverlay", "playlistId"]) ?? '',
      name: traverseString(item, ["title", "text"]) ?? '',
      artists: parsed,
      year: null,
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
    );
  }

  static int? processYear(String? year) {
    return year != null && RegExp(r"^\d{4}$").hasMatch(year)
        ? int.parse(year)
        : null;
  }
}
