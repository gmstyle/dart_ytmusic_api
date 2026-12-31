import 'package:dart_ytmusic_api/parsers/album_parser.dart';
import 'package:dart_ytmusic_api/parsers/playlist_parser.dart';
import 'package:dart_ytmusic_api/parsers/song_parser.dart';
import 'package:dart_ytmusic_api/parsers/video_parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

enum _ArtistCarouselKind {
  albums,
  singles,
  release,
  videos,
  livePerformances,
  featuredOn,
  playlistsByArtist,
  similarArtists,
  other,
}

class ArtistParser {
  static String? carouselTitle(dynamic carousel) {
    final header = carousel is Map ? carousel['header'] : null;
    final basicHeader = header is Map
        ? header['musicCarouselShelfBasicHeaderRenderer']
        : null;
    final titleObj = basicHeader is Map ? basicHeader['title'] : null;
    if (titleObj is Map) {
      final runs = titleObj['runs'];
      if (runs is List && runs.isNotEmpty) {
        return runs[0]['text']?.toString();
      }
      final simple = titleObj['simpleText'];
      if (simple is String) return simple;
    }
    return null;
  }

  static dynamic findCarousel(
    List<dynamic> carousels,
    bool Function(String) test,
  ) {
    for (final c in carousels) {
      final title = carouselTitle(c);
      if (title != null && test(title)) return c;
    }
    return null;
  }

  static const String _albumsDiscographyParams = 'ggMIegYIARoCAQI%3D';
  static const String _singlesDiscographyParams = 'ggMIegYIAhoCAQI%3D';

  static Map<String, dynamic>? _itemRenderer(dynamic item) {
    if (item is! Map) return null;
    final nested =
        item['musicTwoRowItemRenderer'] ??
        item['musicResponsiveListItemRenderer'];
    if (nested is Map) return Map<String, dynamic>.from(nested);
    return Map<String, dynamic>.from(item);
  }

  static Map<String, dynamic>? _firstItemRenderer(dynamic carousel) {
    final contents = parseCarouselContents(carousel);
    if (contents.isEmpty) return null;
    return _itemRenderer(contents.first);
  }

  static String? _browsePageType(Map browse) {
    return traverseString(browse, [
      'browseEndpointContextSupportedConfigs',
      'browseEndpointContextMusicConfig',
      'pageType',
    ]);
  }

  static bool _paramsMatch(String? params, String expected) {
    if (params == null) return false;
    if (params == expected) return true;
    try {
      return Uri.decodeComponent(params) == Uri.decodeComponent(expected);
    } catch (_) {
      return false;
    }
  }

  static _ArtistCarouselKind _releaseKind(dynamic carousel) {
    final params = parseCarouselMore(carousel)?.params;
    if (_paramsMatch(params, _albumsDiscographyParams)) {
      return _ArtistCarouselKind.albums;
    }
    if (_paramsMatch(params, _singlesDiscographyParams)) {
      return _ArtistCarouselKind.singles;
    }
    // Albums cards show only the year; single/EP cards prepend their kind and a
    // separator (`<kind> • <year>`), independent of the display language.
    final renderer = _firstItemRenderer(carousel);
    if (renderer != null) {
      final subtitleRuns = traverseList(renderer, ['subtitle', 'runs']);
      if (subtitleRuns.length > 1) return _ArtistCarouselKind.singles;
      if (subtitleRuns.length == 1) return _ArtistCarouselKind.albums;
    }
    return _ArtistCarouselKind.release;
  }

  /// Classifies an artist-page carousel from its item/renderer structure,
  /// independent of the display language (`hl`).
  static _ArtistCarouselKind _classifyCarousel(dynamic carousel) {
    if (carousel is! Map) return _ArtistCarouselKind.other;
    final renderer = _firstItemRenderer(carousel);
    if (renderer == null) return _ArtistCarouselKind.other;

    final navigation = renderer['navigationEndpoint'];
    if (navigation is! Map) return _ArtistCarouselKind.other;

    final watch = navigation['watchEndpoint'];
    if (watch is Map) {
      final playlistId = watch['playlistId'];
      final hasPlaylistId = playlistId is String && playlistId.isNotEmpty;
      final more = parseCarouselMore(carousel);
      if (hasPlaylistId || more?.pageType == 'MUSIC_PAGE_TYPE_PLAYLIST') {
        return _ArtistCarouselKind.videos;
      }
      return _ArtistCarouselKind.livePerformances;
    }

    final browse = navigation['browseEndpoint'];
    if (browse is! Map) return _ArtistCarouselKind.other;
    final pageType = _browsePageType(Map<String, dynamic>.from(browse));
    switch (pageType) {
      case 'MUSIC_PAGE_TYPE_ALBUM':
        return _releaseKind(carousel);
      case 'MUSIC_PAGE_TYPE_PLAYLIST':
        final more = parseCarouselMore(carousel);
        return more != null && more.browseId.isNotEmpty
            ? _ArtistCarouselKind.playlistsByArtist
            : _ArtistCarouselKind.featuredOn;
      case 'MUSIC_PAGE_TYPE_ARTIST':
      case 'MUSIC_PAGE_TYPE_USER_CHANNEL':
        return _ArtistCarouselKind.similarArtists;
    }
    return _ArtistCarouselKind.other;
  }

  static ({dynamic albums, dynamic singles}) _resolveReleaseCarousels(
    List<dynamic> carousels,
  ) {
    final releaseCarousels = <dynamic>[];
    dynamic albums;
    dynamic singles;
    for (final carousel in carousels) {
      final kind = _classifyCarousel(carousel);
      if (kind == _ArtistCarouselKind.albums) {
        albums ??= carousel;
        releaseCarousels.add(carousel);
      } else if (kind == _ArtistCarouselKind.singles) {
        singles ??= carousel;
        releaseCarousels.add(carousel);
      } else if (kind == _ArtistCarouselKind.release) {
        releaseCarousels.add(carousel);
      }
    }
    for (final carousel in releaseCarousels) {
      if (identical(carousel, albums) || identical(carousel, singles)) {
        continue;
      }
      if (albums == null) {
        albums = carousel;
      } else {
        singles ??= carousel;
      }
    }
    return (albums: albums, singles: singles);
  }

  /// Resolves the artist Albums carousel without relying on its localized title.
  static dynamic findAlbumsCarousel(List<dynamic> carousels) {
    return _resolveReleaseCarousels(carousels).albums;
  }

  /// Resolves the artist Singles & EPs carousel without relying on its title.
  static dynamic findSinglesCarousel(List<dynamic> carousels) {
    return _resolveReleaseCarousels(carousels).singles;
  }

  /// Whether the carousel is the artist Videos or Live performances shelf.
  static bool isVideosCarousel(dynamic carousel) {
    final kind = _classifyCarousel(carousel);
    return kind == _ArtistCarouselKind.videos ||
        kind == _ArtistCarouselKind.livePerformances;
  }

  static List<dynamic> findAllCarousels(
    List<dynamic> carousels,
    bool Function(String) test,
  ) {
    final result = <dynamic>[];
    for (final c in carousels) {
      final title = carouselTitle(c);
      if (title != null && test(title)) result.add(c);
    }
    return result;
  }

  static ArtistFull parse(dynamic data, String artistId) {
    final artistBasic = ArtistBasic(
      artistId: artistId,
      name: traverseString(data, ["header", "title", "text"]) ?? '',
    );

    final carousels = traverseList(data, ["musicCarouselShelfRenderer"]);
    final releaseCarousels = _resolveReleaseCarousels(carousels);
    final albumsCarousel = releaseCarousels.albums;
    final singlesCarousel = releaseCarousels.singles;
    final videosCarousels = <dynamic>[];
    dynamic videosOnlyCarousel;
    dynamic liveCarousel;
    final featuredCarousels = <dynamic>[];
    dynamic playlistsByArtistCarousel;
    dynamic similarCarousel;
    for (final carousel in carousels) {
      switch (_classifyCarousel(carousel)) {
        case _ArtistCarouselKind.videos:
          videosCarousels.add(carousel);
          videosOnlyCarousel ??= carousel;
        case _ArtistCarouselKind.livePerformances:
          videosCarousels.add(carousel);
          liveCarousel ??= carousel;
        case _ArtistCarouselKind.featuredOn:
          featuredCarousels.add(carousel);
        case _ArtistCarouselKind.playlistsByArtist:
          featuredCarousels.add(carousel);
          playlistsByArtistCarousel ??= carousel;
        case _ArtistCarouselKind.similarArtists:
          similarCarousel ??= carousel;
        case _ArtistCarouselKind.albums:
        case _ArtistCarouselKind.singles:
        case _ArtistCarouselKind.release:
        case _ArtistCarouselKind.other:
          break;
      }
    }

    final allVideoContents = <dynamic>[];
    for (final c in videosCarousels) {
      allVideoContents.addAll(parseCarouselContents(c));
    }

    final allFeaturedContents = <dynamic>[];
    for (final c in featuredCarousels) {
      allFeaturedContents.addAll(parseCarouselContents(c));
    }

    final subButton = traverse(data, [
      "header",
      "subscriptionButton",
      "subscribeButtonRenderer",
    ]);
    final isSubscribed = subButton is Map && subButton["subscribed"] is bool
        ? subButton["subscribed"] as bool
        : null;

    return ArtistFull(
      name: artistBasic.name,
      type: "ARTIST",
      artistId: artistId,
      thumbnails: traverseList(data, [
        "header",
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      topSongs: traverseList(data, ["musicShelfRenderer", "contents"])
          .map((item) => SongParser.parseArtistTopSong(item, artistBasic))
          .toList()
          .where((song) => song.videoId.isNotEmpty)
          .toList(),
      topAlbums: parseCarouselContents(albumsCarousel)
          .map((item) => AlbumParser.parseArtistTopAlbum(item, artistBasic))
          .toList()
          .where((album) => album.albumId.isNotEmpty)
          .toList(),
      topSingles: parseCarouselContents(singlesCarousel)
          .map((item) => AlbumParser.parseArtistTopAlbum(item, artistBasic))
          .toList()
          .where(
            (single) =>
                single.albumId.isNotEmpty && single.albumId.startsWith('M'),
          )
          .toList(),
      topVideos: allVideoContents
          .map((item) => VideoParser.parseArtistTopVideo(item, artistBasic))
          .toList(),
      livePerformances: parseCarouselContents(liveCarousel)
          .map((item) => VideoParser.parseArtistTopVideo(item, artistBasic))
          .toList(),
      featuredOn: allFeaturedContents
          .map(
            (item) => PlaylistParser.parseArtistFeaturedOn(item, artistBasic),
          )
          .toList(),
      playlistsByArtist: parseCarouselContents(playlistsByArtistCarousel)
          .map(
            (item) => PlaylistParser.parseArtistFeaturedOn(item, artistBasic),
          )
          .toList(),
      similarArtists: parseCarouselContents(
        similarCarousel,
      ).map((item) => parseSimilarArtists(item)).toList(),
      albumsMore: parseCarouselMore(albumsCarousel),
      singlesMore: parseCarouselMore(singlesCarousel),
      videosMore: parseCarouselMore(videosOnlyCarousel),
      livePerformancesMore: parseCarouselMore(liveCarousel),
      playlistsByArtistMore: parseCarouselMore(playlistsByArtistCarousel),
      subscriberCount: traverseString(data, [
        "header",
        "subscriptionButton",
        "subscribeButtonRenderer",
        "subscriberCountText",
        "text",
      ]),
      monthlyListeners: traverseString(data, [
        "header",
        "monthlyListenerCount",
        "text",
      ]),
      totalViews: _extractTotalViews(data),
      description: _extractDescription(data),
      channelId: _extractSubscriptionChannelId(subButton),
      shuffleId: traverseString(data, [
        "header",
        "playButton",
        "watchEndpoint",
        "playlistId",
      ]),
      radioId: traverseString(data, [
        "header",
        "startRadioButton",
        "watchEndpoint",
        "playlistId",
      ]),
      isSubscribed: isSubscribed,
    );
  }

  static String? _extractSubscriptionChannelId(dynamic subButton) {
    if (subButton is! Map) return null;
    final direct = subButton['channelId'];
    if (direct is String && direct.isNotEmpty) return direct;
    for (final endpointKey in const [
      'subscribeEndpoint',
      'unsubscribeEndpoint',
    ]) {
      for (final id in traverseList(subButton, [endpointKey, 'channelIds'])) {
        if (id is String && id.isNotEmpty) return id;
      }
    }
    return null;
  }

  static List<dynamic> parseCarouselContents(dynamic carousel) {
    if (carousel is! Map) return [];
    final contents = carousel['contents'];
    return contents is List ? contents : [];
  }

  /// Parses the header "More" button (or the header title link) of a carousel
  /// into a browse target.
  static ArtistBrowseMore? parseCarouselMore(dynamic carousel) {
    if (carousel is! Map) return null;
    final header = carousel['header'];
    final basicHeader = header is Map
        ? header['musicCarouselShelfBasicHeaderRenderer']
        : null;
    if (basicHeader is! Map) return null;

    dynamic endpoint = basicHeader['moreContentButton'];
    if (endpoint == null) {
      final title = basicHeader['title'];
      if (title is Map && title['runs'] is List) {
        for (final run in title['runs'] as List) {
          if (run is Map && run['navigationEndpoint'] is Map) {
            endpoint = run['navigationEndpoint'];
            break;
          }
        }
      }
    }
    if (endpoint == null) return null;

    final browseId = traverseString(endpoint, ['browseEndpoint', 'browseId']);
    if (browseId == null || browseId.isEmpty) return null;

    return ArtistBrowseMore(
      title: carouselTitle(carousel) ?? '',
      browseId: browseId,
      params: traverseString(endpoint, ['browseEndpoint', 'params']),
      pageType: traverseString(endpoint, [
        'browseEndpoint',
        'browseEndpointContextSupportedConfigs',
        'browseEndpointContextMusicConfig',
        'pageType',
      ]),
    );
  }

  static String? _extractTotalViews(dynamic data) {
    final descriptionShelf = traverseList(data, [
      "musicDescriptionShelfRenderer",
    ]);
    if (descriptionShelf.isEmpty) return null;
    final subheader = traverseString(descriptionShelf.first, [
      "subheader",
      "text",
    ]);
    return subheader;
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

  static ArtistDetailed parseSearchResult(dynamic item) {
    final columns = traverseList(item, [
      "flexColumns",
      "runs",
    ]).expand((e) => e is List ? e : [e]).toList();

    final title = columns[0];

    String? monthlyListeners;
    final flexColumns = item['flexColumns'] as List<dynamic>?;
    if (flexColumns != null && flexColumns.length > 1) {
      final secondCol =
          flexColumns[1]['musicResponsiveListItemFlexColumnRenderer'];
      final runs = secondCol?['text']?['runs'] as List<dynamic>?;
      if (runs != null && runs.length > 2) {
        monthlyListeners = runs[2]['text'] as String?;
      } else if (runs != null && runs.length == 1) {
        final text = (runs[0]['text'] as String?)?.trim();
        if (text != null && text.isNotEmpty && text != 'Artist') {
          monthlyListeners = text;
        }
      }
    }

    return ArtistDetailed(
      type: "ARTIST",
      artistId:
          traverseString(item, [
            "navigationEndpoint",
            "browseEndpoint",
            "browseId",
          ]) ??
          traverseString(item, ["browseId"]) ??
          '',
      name: traverseString(title, ["text"]) ?? '',
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
      monthlyListeners: monthlyListeners,
    );
  }

  static ArtistDetailed parseSimilarArtists(dynamic item) {
    return ArtistDetailed(
      type: "ARTIST",
      artistId: traverseString(item, ["browseId"]) ?? '',
      name: traverseString(item, ["runs", "text"]) ?? '',
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((item) => ThumbnailFull.fromMap(item)).toList(),
    );
  }

  static ArtistDetailed parseHomeSection(dynamic item) {
    final subscribers = traverseString(item, ["subtitle", "text"]);
    return ArtistDetailed(
      type: "ARTIST",
      artistId:
          traverseString(item, ["title", "browseId"]) ??
          traverseString(item, ["browseId"]) ??
          '',
      name:
          traverseString(item, ["title", "text"]) ??
          traverseString(item, ["runs", "text"]) ??
          '',
      thumbnails: traverseList(item, [
        "thumbnails",
      ]).map((t) => ThumbnailFull.fromMap(t)).toList(),
      monthlyListeners: subscribers,
    );
  }
}
