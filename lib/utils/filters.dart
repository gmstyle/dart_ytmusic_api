import 'package:dart_ytmusic_api/enums.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

bool isTitle(dynamic data) {
  return traverseString(data, [
        "musicVideoType",
      ])?.startsWith("MUSIC_VIDEO_TYPE_") ??
      false;
}

/// Verifica se um objeto representa um artista.
bool isArtist(dynamic data) {
  final pageType = traverseString(data, ["pageType"]);
  return [
    "MUSIC_PAGE_TYPE_USER_CHANNEL",
    "MUSIC_PAGE_TYPE_ARTIST",
  ].contains(pageType);
}

/// Verifica se um objeto representa um álbum.
bool isAlbum(dynamic data) {
  return traverseString(data, ["pageType"]) == "MUSIC_PAGE_TYPE_ALBUM";
}

/// Verifica se um objeto representa uma duração.
bool isDuration(dynamic data) {
  final text = traverseString(data, ["text"]);
  return RegExp(r"(\d{1,2}:)?\d{1,2}:\d{1,2}").hasMatch(text ?? '');
}

/// Whether a `musicResponsiveListItemRenderer` is greyed out as unavailable.
///
/// YouTube Music sets `musicItemRendererDisplayPolicy` to
/// `MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT` on album/playlist/artist
/// rows that still show metadata but cannot be played.
bool isGreyedOutItem(dynamic data) {
  final policy = traverseString(data, ["musicItemRendererDisplayPolicy"]);
  return policy == "MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT";
}

/// Verifica se um item carrega o selo de conteúdo "Explicit" do YouTube Music.
///
/// O badge de conteúdo explícito aparece sob chaves diferentes dependendo do
/// contexto da resposta:
/// - `badges` nos itens de lista (resultados de busca, faixas de álbum,
///   faixas de playlist, top songs de artista);
/// - `subtitleBadges` (plural) nos carrosséis de duas linhas (home,
///   álbuns/singles de artista, related releases);
/// - `subtitleBadge` (singular) no cabeçalho de página (álbum, playlist).
bool hasExplicitBadge(dynamic data) {
  const badgeKeys = ["badges", "subtitleBadges", "subtitleBadge"];

  for (final key in badgeKeys) {
    final iconTypes = traverseList(data, [
      key,
      "musicInlineBadgeRenderer",
      "icon",
      "iconType",
    ]);
    if (iconTypes.contains("MUSIC_EXPLICIT_BADGE")) {
      return true;
    }
  }

  return false;
}

/// Extracts whether an album or playlist header reports a saved/liked state.
///
/// Returns `null` when the response carries no library-toggle or like button
/// (for example on unauthenticated guest responses).
bool? parseHeaderSavedState(dynamic data) {
  final headers = [
    ...traverseList(data, ['musicResponsiveHeaderRenderer']),
    ...traverseList(data, ['musicDetailHeaderRenderer']),
    ...traverseList(data, ['musicEditablePlaylistDetailHeaderRenderer']),
  ];
  final searchRoots = headers.isNotEmpty ? headers : [data];

  for (final root in searchRoots) {
    for (final btn in traverseList(root, ['toggleButtonRenderer'])) {
      if (btn is! Map) continue;
      final iconType =
          traverseString(btn, ['defaultIcon', 'iconType']) ??
          traverseString(btn, ['toggledIcon', 'iconType']) ??
          '';
      if (iconType.contains('LIBRARY') ||
          iconType.contains('BOOKMARK') ||
          iconType.contains('ADD') ||
          iconType.contains('LIKE')) {
        final isToggled = btn['isToggled'];
        if (isToggled is bool) return isToggled;
      }
    }
    for (final btn in traverseList(root, ['likeButtonRenderer'])) {
      if (btn is! Map) continue;
      final status = btn['likeStatus'];
      if (status is String) return status == 'LIKE';
    }
  }
  return null;
}

/// Extracts the viewer's rating (`LIKE`, `DISLIKE`, `INDIFFERENT`) from an
/// Innertube `/next` payload or watch-panel node, returning `null` when absent.
LikeStatus? parseLikeStatus(dynamic data, {String? videoId}) {
  final renderers = traverseList(data, ['likeButtonRenderer']).whereType<Map>();
  if (videoId != null && videoId.isNotEmpty) {
    for (final btn in renderers) {
      final target = btn['target'];
      if (target is Map && target['videoId'] == videoId) {
        final parsed = _likeStatusFromWire(btn['likeStatus']);
        if (parsed != null) return parsed;
      }
    }
  }
  for (final btn in renderers) {
    final parsed = _likeStatusFromWire(btn['likeStatus']);
    if (parsed != null) return parsed;
  }
  for (final entity in traverseList(data, [
    'likeStatusEntity',
  ]).whereType<Map>()) {
    final parsed = _likeStatusFromWire(entity['likeStatus']);
    if (parsed != null) return parsed;
  }
  return null;
}

LikeStatus? _likeStatusFromWire(dynamic raw) {
  return switch (raw?.toString().toUpperCase()) {
    'LIKE' => LikeStatus.like,
    'DISLIKE' => LikeStatus.dislike,
    'INDIFFERENT' => LikeStatus.indifferent,
    _ => null,
  };
}

/// True for YouTube Music system playlists (`LM`, `SE`, `WL`) that cannot be
/// edited via `browse/edit_playlist` or deleted via `playlist/delete`.
bool isSystemPlaylistId(String playlistId) {
  final normalized = playlistId.startsWith('VL')
      ? playlistId.substring(2)
      : playlistId;
  return normalized == 'LM' || normalized == 'SE' || normalized == 'WL';
}

/// Extracts YouTube Music's `musicVideoType` (e.g. `MUSIC_VIDEO_TYPE_ATV`,
/// `MUSIC_VIDEO_TYPE_OMV`, `MUSIC_VIDEO_TYPE_UGC`) from a player response,
/// watch panel renderer, list row, or two-row card.
String? parseMusicVideoType(dynamic item) {
  if (item is! Map) return null;
  return traverseString(item, ['videoDetails', 'musicVideoType']) ??
      traverseString(item['overlay'] ?? item['thumbnailOverlay'], [
        'playNavigationEndpoint',
        'watchEndpoint',
        'watchEndpointMusicSupportedConfigs',
        'watchEndpointMusicConfig',
        'musicVideoType',
      ]) ??
      traverseString(item['navigationEndpoint'], [
        'watchEndpoint',
        'watchEndpointMusicSupportedConfigs',
        'watchEndpointMusicConfig',
        'musicVideoType',
      ]) ??
      traverseString(item['flexColumns'], [
        'navigationEndpoint',
        'watchEndpoint',
        'watchEndpointMusicSupportedConfigs',
        'watchEndpointMusicConfig',
        'musicVideoType',
      ]) ??
      traverseString(item, ['watchEndpointMusicConfig', 'musicVideoType']);
}

/// Whether an Innertube `musicVideoType` identifies an actual video
/// (`OMV`, `UGC`, or `OFFICIAL_SOURCE_MUSIC`) rather than an audio-only
/// track (`ATV`), uploaded track, or podcast episode.
bool isMusicVideoType(String? musicVideoType) {
  return switch (musicVideoType) {
    'MUSIC_VIDEO_TYPE_OMV' ||
    'MUSIC_VIDEO_TYPE_UGC' ||
    'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC' => true,
    _ => false,
  };
}

/// Extracts the `feedbackToken` from a row menu item whose icon is
/// `REMOVE_FROM_HISTORY`, returning `null` when absent.
String? extractRemoveFromHistoryToken(dynamic item) {
  if (item is! Map) return null;
  for (final entry in traverseList(item, ['menu', 'items'])) {
    if (entry is! Map) continue;
    final candidates = <dynamic>[
      entry['menuServiceItemRenderer'],
      ...entry.values,
    ];
    for (final renderer in candidates) {
      if (renderer is! Map) continue;
      if (traverseString(renderer, ['icon', 'iconType']) !=
          'REMOVE_FROM_HISTORY') {
        continue;
      }
      final token = traverseString(renderer, [
        'serviceEndpoint',
        'feedbackEndpoint',
        'feedbackToken',
      ]);
      if (token != null && token.isNotEmpty) {
        return token;
      }
    }
  }
  return null;
}
