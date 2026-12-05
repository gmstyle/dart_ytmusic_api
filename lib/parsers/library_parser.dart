import 'package:dart_ytmusic_api/parsers/album_parser.dart';
import 'package:dart_ytmusic_api/parsers/artist_parser.dart';
import 'package:dart_ytmusic_api/parsers/playlist_parser.dart';
import 'package:dart_ytmusic_api/parsers/podcast_parser.dart';
import 'package:dart_ytmusic_api/parsers/song_parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/artists.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

/// Parses signed-in YouTube Music Library browse pages and add-to-playlist targets.
class LibraryParser {
  LibraryParser._();

  static LibraryPageResult parsePage(dynamic data) {
    final chips = _parseChips(data);
    final sortOptions = _parseSortOptions(data);
    final items = _parseItems(data);
    final continuation = _extractContinuation(data);

    return LibraryPageResult(
      items: items,
      chips: chips,
      sortOptions: sortOptions,
      continuation: continuation,
    );
  }

  static bool _isSystemPlaylistId(String playlistId) {
    final normalized = playlistId.startsWith('VL')
        ? playlistId.substring(2)
        : playlistId;
    return normalized == 'LM' || normalized == 'SE' || normalized == 'WL';
  }

  static List<PlaylistAddTarget> parseAddToPlaylistTargets(dynamic data) {
    final targets = <PlaylistAddTarget>[];
    for (final raw in traverseList(data, ['playlistAddToOptionRenderer'])) {
      if (raw is! Map) continue;
      final playlistId = raw['playlistId'] as String? ?? '';
      final title = _runsText(raw['title']) ?? '';
      if (playlistId.isEmpty ||
          title.isEmpty ||
          _isSystemPlaylistId(playlistId)) {
        continue;
      }
      final contains = raw['containsSelectedVideos'];
      targets.add(
        PlaylistAddTarget(
          playlistId: playlistId,
          title: title,
          privacy: raw['privacy'] as String?,
          containsVideo: contains == 'ALL' || contains == 'SOME',
        ),
      );
    }
    return targets;
  }

  static List<LibraryFilterChip> _parseChips(dynamic data) {
    final chips = <LibraryFilterChip>[];
    for (final raw in traverseList(data, ['chipCloudChipRenderer'])) {
      if (raw is! Map) continue;
      final title = _runsText(raw['text']) ?? '';
      if (title.isEmpty) continue;
      final isSelected = raw['isSelected'] == true;
      final endpointRoot = isSelected
          ? (raw['onDeselectedCommand'] ?? raw['navigationEndpoint'])
          : raw['navigationEndpoint'];
      final browse = _firstMap(endpointRoot, 'browseEndpoint');
      final browseId = browse?['browseId'] as String?;
      if (browseId == null || browseId.isEmpty) continue;
      chips.add(
        LibraryFilterChip(
          title: title,
          browseId: browseId,
          params: browse?['params'] as String?,
          isSelected: isSelected,
        ),
      );
    }
    return chips;
  }

  static List<LibrarySortOption> _parseSortOptions(dynamic data) {
    final buttons = traverseList(data, ['musicSortFilterButtonRenderer']);
    if (buttons.isEmpty) return const [];
    final button = buttons.first;
    if (button is! Map) return const [];
    final currentTitle = _runsText(button['title']);
    final options = <LibrarySortOption>[];
    for (final item in traverseList(button['menu'], [
      'musicMultiSelectMenuItemRenderer',
    ])) {
      if (item is! Map) continue;
      final title = _runsText(item['title']) ?? '';
      if (title.isEmpty) continue;
      final continuation = traverseString(item['selectedCommand'], [
        'reloadContinuationData',
        'continuation',
      ]);
      if (continuation == null || continuation.isEmpty) continue;
      options.add(
        LibrarySortOption(
          title: title,
          continuation: continuation,
          isSelected: title == currentTitle,
        ),
      );
    }
    return options;
  }

  static List<Object> _parseItems(dynamic data) {
    final items = <Object>[];
    _walkItems(data, items);
    return items;
  }

  static void _walkItems(dynamic node, List<Object> out) {
    if (node is List) {
      for (final elem in node) {
        _walkItems(elem, out);
      }
      return;
    }
    if (node is! Map) return;

    if (node.containsKey('musicTwoRowItemRenderer')) {
      final parsed = _parseTwoRow(node['musicTwoRowItemRenderer']);
      if (parsed != null) out.add(parsed);
      return;
    }
    if (node.containsKey('musicResponsiveListItemRenderer')) {
      final parsed = _parseResponsiveRow(
        node['musicResponsiveListItemRenderer'],
      );
      if (parsed != null) out.add(parsed);
      return;
    }
    if (node.containsKey('musicMultiRowListItemRenderer')) {
      final parsed = _parseMultiRow(node['musicMultiRowListItemRenderer']);
      if (parsed != null) out.add(parsed);
      return;
    }

    for (final value in node.values) {
      _walkItems(value, out);
    }
  }

  static Object? _parseTwoRow(dynamic renderer) {
    if (renderer is! Map) return null;
    try {
      final nav = renderer['navigationEndpoint'];
      final browseEndpoint = nav is Map ? nav['browseEndpoint'] : null;
      final browseId = browseEndpoint is Map
          ? browseEndpoint['browseId'] as String?
          : null;
      final pageType =
          traverseString(nav, ['pageType']) ??
          traverseString(renderer['title'], ['pageType']) ??
          '';

      final watchVideoId = traverseString(nav, ['watchEndpoint', 'videoId']);
      if (watchVideoId != null && watchVideoId.isNotEmpty) {
        return SongParser.parseHomeTwoRow(renderer);
      }

      if (browseId != null && browseId.startsWith('MPED')) {
        return PodcastParser.parseHomeEpisode(renderer);
      }

      if (pageType.contains('ARTIST') ||
          pageType.contains('USER_CHANNEL') ||
          (browseId != null &&
              (browseId.startsWith('UC') || browseId.startsWith('MPLA')))) {
        final artist = ArtistParser.parseHomeSection(renderer);
        return _normalizeArtistDetailed(artist, fallbackBrowseId: browseId);
      }

      if (pageType == 'MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE' ||
          (browseId != null && browseId.startsWith('MPSP'))) {
        return PodcastParser.parseHomeSection(renderer);
      }

      if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
          (browseId != null && browseId.startsWith('MPREb'))) {
        final album = AlbumParser.parseHomeSection(renderer);
        if (album.albumId.isEmpty && browseId != null && browseId.isNotEmpty) {
          return AlbumDetailed(
            type: album.type,
            albumId: browseId,
            playlistId: album.playlistId,
            name: album.name,
            artists: album.artists,
            year: album.year,
            thumbnails: album.thumbnails,
            isExplicit: album.isExplicit,
          );
        }
        return album;
      }

      final playlist = PlaylistParser.parseHomeSection(renderer);
      if (playlist.playlistId.isEmpty &&
          browseId != null &&
          browseId.isNotEmpty) {
        final cleanId = browseId.startsWith('VL')
            ? browseId.substring(2)
            : browseId;
        return PlaylistDetailed(
          type: playlist.type,
          playlistId: cleanId,
          name: playlist.name,
          artists: playlist.artists,
          thumbnails: playlist.thumbnails,
          isExplicit: playlist.isExplicit,
        );
      }
      return playlist;
    } catch (_) {
      return null;
    }
  }

  static Object? _parseResponsiveRow(dynamic renderer) {
    if (renderer is! Map) return null;
    try {
      final videoId =
          traverseString(renderer, ['playlistItemData', 'videoId']) ??
          traverseString(renderer, [
            'overlay',
            'musicItemThumbnailOverlayRenderer',
            'content',
            'musicPlayButtonRenderer',
            'playNavigationEndpoint',
            'watchEndpoint',
            'videoId',
          ]) ??
          traverseString(renderer, ['watchEndpoint', 'videoId']);
      if (videoId != null && videoId.isNotEmpty) {
        return SongParser.parseSearchResult(renderer);
      }

      final nav =
          renderer['navigationEndpoint'] ??
          traverseList(renderer, [
            'flexColumns',
            'musicResponsiveListItemFlexColumnRenderer',
            'text',
            'runs',
            'navigationEndpoint',
          ]).firstOrNull;
      final browseId =
          traverseString(nav, ['browseEndpoint', 'browseId']) ??
          traverseString(renderer, ['browseId']) ??
          '';
      final pageType = traverseString(nav, ['pageType']) ?? '';

      if (pageType.contains('ARTIST') ||
          pageType.contains('USER_CHANNEL') ||
          browseId.startsWith('UC') ||
          browseId.startsWith('MPLA')) {
        final artist = ArtistParser.parseSearchResult(renderer);
        return _normalizeArtistDetailed(artist, fallbackBrowseId: browseId);
      }

      if (pageType == 'MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE' ||
          browseId.startsWith('MPSP')) {
        return PodcastParser.parseSearchResult(renderer);
      }

      if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' || browseId.startsWith('MPREb')) {
        return AlbumParser.parseSearchResult(renderer);
      }

      if (pageType == 'MUSIC_PAGE_TYPE_PLAYLIST' || browseId.startsWith('VL')) {
        return _parsePlaylistRow(renderer, browseId);
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  static Object? _parseMultiRow(dynamic renderer) {
    if (renderer is! Map) return null;
    try {
      final ep = PodcastParser.parseHomeEpisode(renderer);
      return ep.videoId.isEmpty ? null : ep;
    } catch (_) {
      return null;
    }
  }

  static PlaylistDetailed _parsePlaylistRow(Map renderer, String browseId) {
    final columns = traverseList(renderer, [
      'flexColumns',
      'runs',
    ]).expand((e) => e is Iterable ? e : [e]).toList();
    final title = columns.isNotEmpty
        ? traverseString(columns[0], ['text']) ?? ''
        : '';
    final parsedArtists = parseArtistRuns(columns);
    var playlistId =
        traverseString(renderer, ['overlay', 'playlistId']) ?? browseId;
    if (playlistId.startsWith('VL')) {
      playlistId = playlistId.substring(2);
    }
    return PlaylistDetailed(
      type: 'PLAYLIST',
      playlistId: playlistId,
      name: title,
      artists: parsedArtists,
      thumbnails: traverseList(renderer, [
        'thumbnails',
      ]).map((t) => ThumbnailFull.fromMap(t)).toList(),
      isExplicit: hasExplicitBadge(renderer),
    );
  }

  static ArtistDetailed _normalizeArtistDetailed(
    ArtistDetailed artist, {
    String? fallbackBrowseId,
  }) {
    var id = artist.artistId.isNotEmpty
        ? artist.artistId
        : (fallbackBrowseId ?? '');
    if (id.startsWith('MPLA')) {
      id = id.substring(4);
    }
    if (id == artist.artistId) return artist;
    return ArtistDetailed(
      type: artist.type,
      artistId: id,
      name: artist.name,
      thumbnails: artist.thumbnails,
      monthlyListeners: artist.monthlyListeners,
    );
  }

  static String? _extractContinuation(dynamic data) {
    for (final renderer in traverseList(data, ['continuationItemRenderer'])) {
      if (renderer is! Map) continue;
      final token = traverseString(renderer, [
        'continuationEndpoint',
        'continuationCommand',
        'token',
      ]);
      if (token != null && token.isNotEmpty) return token;
    }
    for (final next in traverseList(data, ['nextContinuationData'])) {
      if (next is! Map) continue;
      final token = next['continuation'];
      if (token is String && token.isNotEmpty) return token;
    }
    return null;
  }

  static Map<String, dynamic>? _firstMap(dynamic node, String key) {
    if (node is Map) {
      if (node[key] is Map) {
        return Map<String, dynamic>.from(node[key] as Map);
      }
      for (final value in node.values) {
        final found = _firstMap(value, key);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final value in node) {
        final found = _firstMap(value, key);
        if (found != null) return found;
      }
    }
    return null;
  }

  static String? _runsText(dynamic node) {
    if (node is! Map) return null;
    final simple = node['simpleText'];
    if (simple is String && simple.isNotEmpty) return simple;
    final runs = node['runs'];
    if (runs is List) {
      final text = runs
          .map((r) => r is Map ? r['text']?.toString() ?? '' : '')
          .join();
      if (text.isNotEmpty) return text;
    }
    return null;
  }
}
