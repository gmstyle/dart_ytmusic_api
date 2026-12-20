import 'package:dart_ytmusic_api/parsers/parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/artists.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

class VideoParser {
  static VideoFull parse(
    dynamic data, {
    bool isExplicit = false,
    List<ArtistBasic>? artists,
    String? musicVideoType,
  }) {
    final resolvedMusicVideoType =
        traverseString(data, ["videoDetails", "musicVideoType"]) ??
        musicVideoType;
    return VideoFull(
      type: resolvedMusicVideoType == null
          ? "VIDEO"
          : (isMusicVideoType(resolvedMusicVideoType) ? "VIDEO" : "SONG"),
      videoId: traverseString(data, ["videoDetails", "videoId"]) ?? '',
      name: traverseString(data, ["videoDetails", "title"]) ?? '',
      artists: artists != null && artists.isNotEmpty
          ? artists
          : [
              ArtistBasic(
                artistId: traverseString(data, ["videoDetails", "channelId"]),
                name: traverseString(data, ["author"]) ?? '',
              ),
            ],
      duration: int.parse(
        traverseString(data, ["videoDetails", "lengthSeconds"]) ?? '0',
      ),
      thumbnails: traverseList(data, [
        "videoDetails",
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      unlisted: traverse(data, ["unlisted"]),
      familySafe: traverse(data, ["familySafe"]),
      paid: traverse(data, ["paid"]),
      tags: traverseList(data, ["tags"]).whereType<String>().toList(),
      viewCount: int.tryParse(
        traverseString(data, ["videoDetails", "viewCount"]) ?? '',
      ),
      publishDate: traverseString(data, [
        "microformat",
        "microformatDataRenderer",
        "publishDate",
      ]),
      category: traverseString(data, [
        "microformat",
        "microformatDataRenderer",
        "category",
      ]),
      uploadDate: traverseString(data, [
        "microformat",
        "microformatDataRenderer",
        "uploadDate",
      ]),
      musicVideoType: resolvedMusicVideoType,
      isExplicit: isExplicit,
    );
  }

  static String? _videoIdFromItem(dynamic item) {
    return traverseString(item, ["playlistItemData", "videoId"]) ??
        traverseString(item, ["playNavigationEndpoint", "videoId"]) ??
        traverseString(item, [
          "navigationEndpoint",
          "watchEndpoint",
          "videoId",
        ]);
  }

  static final RegExp _viewCountPattern = RegExp(
    r'[\d.,]+\s*(?:[KMBT]|mil|mln|mila|million|billion)?\s*'
    r'(?:views?|plays?|visualizzazioni|riproduzioni|vistas?|reproducciones|'
    r'visualizações|visualizacoes|aufrufe|vues|weergaven|wyświetlenia|'
    r'visningar|visninger|katselut)\b',
    caseSensitive: false,
  );

  static String? _viewCountFromFlexColumns(dynamic item) {
    if (item is! Map) return null;
    final flexColumns = item['flexColumns'];
    if (flexColumns is! List || flexColumns.length < 2) return null;
    final second = flexColumns[1];
    if (second is! Map) return null;
    final column = second['musicResponsiveListItemFlexColumnRenderer'];
    if (column is! Map) return null;
    final text = column['text'];
    if (text is! Map) return null;
    final runs = text['runs'];
    if (runs is! List) return null;
    for (final run in runs) {
      if (run is! Map) continue;
      final runText = run['text']?.toString().trim() ?? '';
      if (runText.isNotEmpty && _viewCountPattern.hasMatch(runText)) {
        return runText;
      }
    }
    return null;
  }

  static VideoDetailed parseSearchResult(dynamic item) {
    final columns = traverseList(item, [
      "flexColumns",
      "runs",
    ]).expand((e) => e is Iterable ? e : [e]).toList();

    final title = columns.firstWhere(
      isTitle,
      orElse: () => columns.isNotEmpty ? columns[0] : null,
    );
    final duration = columns.firstWhere(isDuration, orElse: () => null);
    final parsedArtists = parseArtistRuns(columns);
    final artists = parsedArtists.isNotEmpty
        ? parsedArtists
        : [
            ArtistBasic(
              artistId: traverseString(columns.length > 1 ? columns[1] : null, [
                "browseId",
              ]),
              name:
                  traverseString(columns.length > 1 ? columns[1] : null, [
                    "text",
                  ]) ??
                  '',
            ),
          ];

    final viewCount = _viewCountFromFlexColumns(item);
    final musicVideoType = parseMusicVideoType(item);

    return VideoDetailed(
      type: musicVideoType == null
          ? "VIDEO"
          : (isMusicVideoType(musicVideoType) ? "VIDEO" : "SONG"),
      videoId: _videoIdFromItem(item) ?? '',
      name: traverseString(title, ["text"]) ?? '',
      artists: artists,
      duration: Parser.parseDuration(duration?['text']),
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      viewCount: viewCount,
      isExplicit: hasExplicitBadge(item),
      isPlayable: !isGreyedOutItem(item),
      musicVideoType: musicVideoType,
    );
  }

  static VideoDetailed parseArtistTopVideo(
    dynamic item,
    ArtistBasic artistBasic,
  ) {
    final musicVideoType = parseMusicVideoType(item);

    return VideoDetailed(
      type: musicVideoType == null
          ? "VIDEO"
          : (isMusicVideoType(musicVideoType) ? "VIDEO" : "SONG"),
      videoId: traverseString(item, ["videoId"]) ?? '',
      name: traverseString(item, ["runs", "text"]) ?? '',
      artists: artistsOrFallback(parseArtistsFromSubtitle(item), artistBasic),
      duration: null,
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
      isPlayable: !isGreyedOutItem(item),
      musicVideoType: musicVideoType,
    );
  }

  static VideoDetailed? parsePlaylistVideo(dynamic item) {
    final flexColumns = traverseList(item, [
      'flexColumns',
      'runs',
    ]).expand((e) => e is Iterable ? e : [e]).toList();
    final fixedColumns = traverseList(item, [
      'fixedColumns',
      'runs',
    ]).expand((e) => e is Iterable ? e : [e]).toList();

    final title = flexColumns.firstWhere(
      isTitle,
      orElse: () => flexColumns.isNotEmpty ? flexColumns[0] : null,
    );
    final duration = fixedColumns.firstWhere(
      isDuration,
      orElse: () => flexColumns.firstWhere(isDuration, orElse: () => null),
    );
    final parsedArtists = parseArtistRuns(flexColumns);
    final artists = parsedArtists.isNotEmpty
        ? parsedArtists
        : [
            ArtistBasic(
              name:
                  traverseString(
                    flexColumns.length > 1 ? flexColumns[1] : null,
                    ["text"],
                  ) ??
                  '',
              artistId: traverseString(
                flexColumns.length > 1 ? flexColumns[1] : null,
                ["browseId"],
              ),
            ),
          ];

    final videoId =
        _videoIdFromItem(item) ??
        () {
          final firstThumb = traverseList(item, ["thumbnails"]).firstOrNull;
          final url = firstThumb is Map && firstThumb['url'] is String
              ? firstThumb['url'] as String
              : '';
          return RegExp(
            r"https:\/\/i\.ytimg\.com\/vi\/(.+)\/",
          ).firstMatch(url)?.group(1);
        }();

    if (videoId == null || videoId.isEmpty) {
      return null;
    }

    final musicVideoType = parseMusicVideoType(item);

    return VideoDetailed(
      type: musicVideoType == null
          ? "VIDEO"
          : (isMusicVideoType(musicVideoType) ? "VIDEO" : "SONG"),
      videoId: videoId,
      name: traverseString(title, ["text"]) ?? '',
      artists: artists,
      duration: Parser.parseDuration(
        duration is Map ? duration['text'] : duration?.toString(),
      ),
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      isExplicit: hasExplicitBadge(item),
      isPlayable: !isGreyedOutItem(item),
      setVideoId: _setVideoIdFromItem(item),
      musicVideoType: musicVideoType,
    );
  }

  static String? _setVideoIdFromItem(dynamic item) {
    final direct =
        traverseString(item, ["playlistItemData", "playlistSetVideoId"]) ??
        traverseString(item, ["playlistItemData", "setVideoId"]);
    if (direct != null && direct.isNotEmpty) return direct;
    for (final endpoint in traverseList(item, ["playlistEditEndpoint"])) {
      if (endpoint is! Map) continue;
      final actions = endpoint["actions"];
      if (actions is! List) continue;
      for (final action in actions) {
        if (action is Map && action["action"] == "ACTION_REMOVE_VIDEO") {
          final id = action["setVideoId"] as String?;
          if (id != null && id.isNotEmpty) return id;
        }
      }
    }
    return null;
  }
}
