import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/artists.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';

/// Parses YouTube Music `MUSIC_PAGE_TYPE_TRACK_CREDITS` (`MPTC<videoId>`)
/// browse responses.
class CreditsParser {
  static final RegExp _yearExp = RegExp(r'\b(19|20)\d{2}\b');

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

  /// Parses a raw track credits browse payload into [SongCredits], or returns
  /// `null` when no `dismissableDialogRenderer` is present.
  static SongCredits? parse(dynamic data, String videoId) {
    final dialog = traverse(data, ['dismissableDialogRenderer']);
    if (dialog is! Map) return null;

    final dialogTitle = dialog['title'] is String
        ? (dialog['title'] as String).trim()
        : traverseString(dialog, ['title', 'text'])?.trim();

    final sections = <SongCreditSection>[];
    final rawSections = dialog['sections'];
    if (rawSections is List) {
      for (final item in rawSections) {
        final section = item is Map
            ? item['dismissableDialogContentSectionRenderer']
            : null;
        if (section is! Map) continue;

        final title = _joinRuns(section['title']).trim();
        final subtitleText = _joinRuns(section['subtitle']);
        final entries = subtitleText
            .split('\n')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        if (title.isEmpty && entries.isEmpty) continue;
        sections.add(SongCreditSection(title: title, entries: entries));
      }
    }

    final metadata = dialog['metadata'] is Map
        ? (dialog['metadata'] as Map)['musicMultiRowListItemRenderer']
        : null;

    var resolvedVideoId = videoId;
    var title = '';
    var artists = <ArtistBasic>[];
    var thumbnails = <ThumbnailFull>[];
    int? year;
    String? musicVideoType;
    String? description;

    if (metadata is Map) {
      title = _joinRuns(metadata['title']).trim();
      resolvedVideoId =
          traverseString(metadata, ['title', 'watchEndpoint', 'videoId']) ??
          videoId;
      musicVideoType = parseMusicVideoType(metadata['title']);
      final subtitleRuns = metadata['subtitle'] is Map
          ? (metadata['subtitle'] as Map)['runs']
          : null;
      if (subtitleRuns is List) {
        artists = parseArtistRuns(subtitleRuns);
      }
      thumbnails = traverseList(metadata, ['thumbnails'])
          .whereType<Map>()
          .map((e) => ThumbnailFull.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      final secondTitleText = _joinRuns(metadata['secondTitle']);
      final yearMatch = _yearExp.firstMatch(secondTitleText);
      if (yearMatch != null) {
        year = int.tryParse(yearMatch.group(0)!);
      }

      final descText = _joinRuns(metadata['description']).trim();
      if (descText.isNotEmpty) {
        description = descText;
      }
    }

    return SongCredits(
      videoId: resolvedVideoId,
      title: title,
      dialogTitle: (dialogTitle != null && dialogTitle.isNotEmpty)
          ? dialogTitle
          : null,
      artists: artists,
      thumbnails: thumbnails,
      year: year,
      musicVideoType: musicVideoType,
      description: description,
      sections: sections,
    );
  }
}
