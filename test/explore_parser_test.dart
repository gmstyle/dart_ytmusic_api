import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:dart_ytmusic_api/parsers/explore_parser.dart';
import 'package:test/test.dart';

void main() {
  group('ExploreParser.parseExplore', () {
    late Map<String, dynamic> fixture;

    setUpAll(() {
      final raw = File('test/fixtures/explore_raw.json').readAsStringSync();
      fixture = jsonDecode(raw) as Map<String, dynamic>;
    });

    test('parses new releases, new videos, trending, and moods', () {
      final result = ExploreParser.parseExplore(fixture);

      expect(result.newReleases, isNotEmpty);
      expect(result.newReleases.first.albumId, isNotEmpty);
      expect(result.newReleases.first.name, isNotEmpty);

      expect(result.newVideos, isNotEmpty);
      expect(result.newVideos.first.videoId, isNotEmpty);
      expect(result.newVideos.first.name, isNotEmpty);

      expect(result.trending, isNotEmpty);
      final firstTrending = result.trending.first;
      expect(firstTrending.videoId, isNotEmpty);
      expect(firstTrending.name, isNotEmpty);
      expect(firstTrending.artists, isNotEmpty);
      expect(firstTrending.thumbnails, isNotEmpty);
      expect(firstTrending.playCount, isNotNull);
      expect(result.trendingTitle, isNotNull);
      expect(result.trendingTitle, isNotEmpty);
      if (result.trendingPlaylistId != null) {
        expect(result.trendingPlaylistId!.startsWith('VL'), isFalse);
      }

      expect(result.moods, isNotEmpty);
      expect(result.moods.first.title, isNotEmpty);
      expect(result.moods.first.params, isNotEmpty);
    });

    test('returns empty ExploreResult on malformed input', () {
      final result = ExploreParser.parseExplore(<String, dynamic>{});
      expect(result.newReleases, isEmpty);
      expect(result.newVideos, isEmpty);
      expect(result.trending, isEmpty);
      expect(result.trendingPlaylistId, isNull);
      expect(result.trendingTitle, isNull);
      expect(result.moods, isEmpty);
    });
  });
}
