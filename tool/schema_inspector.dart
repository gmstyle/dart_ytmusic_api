// Internal tooling helper for inspecting and sanitizing raw Innertube JSON.
// Not exported from lib/.
import 'dart:collection';

/// Known `FEmusic_*` browse IDs currently referenced by `lib/enums.dart` or
/// `lib/parsers/`.
const Set<String> knownFeBrowseIds = {
  'FEmusic_home',
  'FEmusic_charts',
  'FEmusic_moods_and_genres',
  'FEmusic_moods_and_genres_category',
  'FEmusic_new_releases',
  'FEmusic_new_releases_albums',
  'FEmusic_new_releases_videos',
  'FEmusic_library_landing',
  'FEmusic_liked_playlists',
  'FEmusic_liked_videos',
  'FEmusic_liked_albums',
  'FEmusic_library_corpus_track_artists',
  'FEmusic_library_corpus_artists',
  'FEmusic_library_non_music_audio_list',
  'FEmusic_history',
  'FEmusic_explore',
};

/// Known `MUSIC_PAGE_TYPE_*` values currently handled by the library.
const Set<String> knownPageTypes = {
  'MUSIC_PAGE_TYPE_ALBUM',
  'MUSIC_PAGE_TYPE_ARTIST',
  'MUSIC_PAGE_TYPE_PLAYLIST',
  'MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE',
  'MUSIC_PAGE_TYPE_NON_MUSIC_AUDIO_TRACK_PAGE',
  'MUSIC_PAGE_TYPE_USER_CHANNEL',
  'MUSIC_PAGE_TYPE_TRACK_LYRICS',
  'MUSIC_PAGE_TYPE_TRACK_RELATED',
  'MUSIC_PAGE_TYPE_TRACK_CREDITS',
  'MUSIC_PAGE_TYPE_LIBRARY_CONTENT_LANDING_PAGE',
  'MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY',
};

/// Known `MUSIC_VIDEO_TYPE_*` values currently handled by the library.
const Set<String> knownMusicVideoTypes = {
  'MUSIC_VIDEO_TYPE_ATV',
  'MUSIC_VIDEO_TYPE_OMV',
  'MUSIC_VIDEO_TYPE_UGC',
  'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC',
  'MUSIC_VIDEO_TYPE_PODCAST_EPISODE',
};

/// Known Innertube renderer keys currently parsed in `lib/parsers/` or
/// `lib/types.dart`.
const Set<String> knownRenderers = {
  'musicResponsiveListItemRenderer',
  'musicResponsiveListItemFlexColumnRenderer',
  'musicResponsiveListItemFixedColumnRenderer',
  'musicTwoRowItemRenderer',
  'musicCarouselShelfRenderer',
  'musicCarouselShelfBasicHeaderRenderer',
  'musicShelfRenderer',
  'musicPlaylistShelfRenderer',
  'musicResponsiveHeaderRenderer',
  'musicDetailHeaderRenderer',
  'musicImmersiveHeaderRenderer',
  'musicVisualHeaderRenderer',
  'musicDescriptionShelfRenderer',
  'musicCardShelfRenderer',
  'musicQueueRenderer',
  'musicNavigationButtonRenderer',
  'musicMultiRowListItemRenderer',
  'musicEditablePlaylistDetailHeaderRenderer',
  'playlistPanelRenderer',
  'playlistPanelVideoRenderer',
  'playlistPanelVideoWrapperRenderer',
  'playlistAddToOptionRenderer',
  'singleColumnBrowseResultsRenderer',
  'singleColumnMusicWatchNextResultsRenderer',
  'watchNextTabbedResultsRenderer',
  'sectionListRenderer',
  'itemSectionRenderer',
  'gridRenderer',
  'tabRenderer',
  'chipCloudRenderer',
  'chipCloudChipRenderer',
  'subscribeButtonRenderer',
  'likeButtonRenderer',
  'toggleButtonRenderer',
  'buttonRenderer',
  'menuRenderer',
  'menuNavigationItemRenderer',
  'menuServiceItemRenderer',
  'toggleMenuServiceItemRenderer',
  'activeAccountHeaderRenderer',
  'musicInlineBadgeRenderer',
  'searchSuggestionsSectionRenderer',
  'searchSuggestionRenderer',
  'dropdownRenderer',
  'dropdownItemRenderer',
  'musicSideAlignedItemRenderer',
  'continuationItemRenderer',
  'addToPlaylistRenderer',
  'dismissableDialogRenderer',
  'dismissableDialogContentSectionRenderer',
  'elementRenderer',
  'gridHeaderRenderer',
  'menuServiceItemDownloadRenderer',
  'modalWithTitleAndButtonRenderer',
  'musicCustomIndexColumnRenderer',
  'musicHeaderRenderer',
  'musicItemThumbnailOverlayRenderer',
  'musicMenuItemDividerRenderer',
  'musicMenuTitleRenderer',
  'musicMultiSelectMenuItemRenderer',
  'musicMultiSelectMenuRenderer',
  'musicPlayButtonRenderer',
  'musicShelfDividerRenderer',
  'musicSortFilterButtonRenderer',
  'musicThumbnailRenderer',
  'notificationActionRenderer',
  'notificationTextRenderer',
  'thumbnailRenderer',
};

const Set<String> _droppedKeys = {
  'responseContext',
  'trackingParams',
  'clickTrackingParams',
  'loggingContext',
  'serializedShareEntity',
};

const Set<String> _redactedKeys = {
  'visitorData',
  'email',
  'accountName',
  'channelHandle',
  'datasyncId',
  'userSessionId',
  'delegatedSessionId',
  'authorization',
  'cookie',
};

final RegExp _emailPattern = RegExp(r'[^\s@]+@[^\s@]+\.[^\s@]+');

/// Inventory of Innertube structural tokens discovered in a JSON payload.
class SchemaReport {
  SchemaReport({
    required Set<String> renderers,
    required Set<String> pageTypes,
    required Set<String> musicVideoTypes,
    required Set<String> feBrowseIds,
  }) : renderers = SplayTreeSet<String>.from(renderers),
       pageTypes = SplayTreeSet<String>.from(pageTypes),
       musicVideoTypes = SplayTreeSet<String>.from(musicVideoTypes),
       feBrowseIds = SplayTreeSet<String>.from(feBrowseIds);

  final SplayTreeSet<String> renderers;
  final SplayTreeSet<String> pageTypes;
  final SplayTreeSet<String> musicVideoTypes;
  final SplayTreeSet<String> feBrowseIds;

  SplayTreeSet<String> get unknownRenderers =>
      SplayTreeSet<String>.from(renderers.difference(knownRenderers));

  SplayTreeSet<String> get unknownPageTypes =>
      SplayTreeSet<String>.from(pageTypes.difference(knownPageTypes));

  SplayTreeSet<String> get unknownMusicVideoTypes => SplayTreeSet<String>.from(
    musicVideoTypes.difference(knownMusicVideoTypes),
  );

  SplayTreeSet<String> get unknownFeBrowseIds =>
      SplayTreeSet<String>.from(feBrowseIds.difference(knownFeBrowseIds));

  String formatSummary() {
    final buf = StringBuffer()
      ..writeln('=== Innertube Schema Report ===')
      ..writeln(
        'Renderers: ${renderers.length} total, ${unknownRenderers.length} unknown',
      )
      ..writeln(
        'Page types: ${pageTypes.length} total, ${unknownPageTypes.length} unknown',
      )
      ..writeln(
        'Music video types: ${musicVideoTypes.length} total, '
        '${unknownMusicVideoTypes.length} unknown',
      )
      ..writeln(
        'FEmusic browseIds: ${feBrowseIds.length} total, '
        '${unknownFeBrowseIds.length} unknown',
      );

    void writeSection(String label, Set<String> values) {
      if (values.isEmpty) return;
      buf.writeln('\n$label:');
      for (final value in values) {
        buf.writeln('  - $value');
      }
    }

    writeSection('Unknown renderers', unknownRenderers);
    writeSection('Unknown MUSIC_PAGE_TYPE_*', unknownPageTypes);
    writeSection('Unknown MUSIC_VIDEO_TYPE_*', unknownMusicVideoTypes);
    writeSection('Unknown FEmusic_* browseIds', unknownFeBrowseIds);

    return buf.toString().trimRight();
  }
}

/// Recursively walks [data] and collects renderer keys, `MUSIC_PAGE_TYPE_*`,
/// `MUSIC_VIDEO_TYPE_*`, and `FEmusic_*` identifiers.
SchemaReport inspectInnertubeSchema(dynamic data, {int maxDepth = 64}) {
  final renderers = <String>{};
  final pageTypes = <String>{};
  final musicVideoTypes = <String>{};
  final feBrowseIds = <String>{};

  void collectString(String value) {
    if (value.startsWith('MUSIC_PAGE_TYPE_')) {
      pageTypes.add(value);
    } else if (value.startsWith('MUSIC_VIDEO_TYPE_')) {
      musicVideoTypes.add(value);
    } else if (value.startsWith('FEmusic_')) {
      feBrowseIds.add(value);
    }
  }

  void walk(dynamic node, int depth) {
    if (depth > maxDepth || node == null) return;
    if (node is String) {
      collectString(node);
      return;
    }
    if (node is Map) {
      for (final entry in node.entries) {
        final key = entry.key.toString();
        if (key.endsWith('Renderer')) {
          renderers.add(key);
        }
        walk(entry.value, depth + 1);
      }
      return;
    }
    if (node is List) {
      for (final item in node) {
        walk(item, depth + 1);
      }
    }
  }

  walk(data, 0);
  return SchemaReport(
    renderers: renderers,
    pageTypes: pageTypes,
    musicVideoTypes: musicVideoTypes,
    feBrowseIds: feBrowseIds,
  );
}

/// Returns a deep copy of [data] with tracking/context noise dropped and
/// session/account PII values redacted for safe fixture commits.
///
/// Preserves `frameworkUpdates` because parsers read `likeStatusEntity` from it.
dynamic sanitizeInnertubeJson(dynamic data) {
  dynamic clean(dynamic node) {
    if (node is String) {
      if (_emailPattern.hasMatch(node)) {
        return node.replaceAll(_emailPattern, '<REDACTED>');
      }
      return node;
    }
    if (node is Map) {
      final out = <String, dynamic>{};
      for (final entry in node.entries) {
        final key = entry.key.toString();
        if (_droppedKeys.contains(key)) {
          continue;
        }
        if (_redactedKeys.contains(key)) {
          out[key] = '<REDACTED>';
          continue;
        }
        out[key] = clean(entry.value);
      }
      return out;
    }
    if (node is List) {
      return node.map(clean).toList();
    }
    return node;
  }

  return clean(data);
}
