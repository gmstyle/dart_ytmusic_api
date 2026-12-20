import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../tool/schema_inspector.dart';

void main() {
  group('inspectInnertubeSchema', () {
    test('extracts known tokens from existing fixtures without throwing', () {
      for (final path in const [
        'test/fixtures/album_antidroga_header_and_track.json',
        'test/fixtures/search_song_antidroga.json',
        'test/fixtures/next_tracks_sample.json',
      ]) {
        final data = jsonDecode(File(path).readAsStringSync());
        final report = inspectInnertubeSchema(data);
        expect(report.renderers, isNotEmpty, reason: 'No renderers in $path');
      }
    });

    test('recognizes artist discography page type and card shelf', () {
      final data = jsonDecode(
        File('test/fixtures/artist_sections_mariah.json').readAsStringSync(),
      );
      final report = inspectInnertubeSchema(data);
      expect(report.pageTypes, contains('MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY'));
      expect(report.unknownPageTypes, isEmpty);

      final search = jsonDecode(
        File(
          'test/fixtures/search_top_result_daft_punk.json',
        ).readAsStringSync(),
      );
      final searchReport = inspectInnertubeSchema(search);
      expect(searchReport.renderers, contains('musicCardShelfRenderer'));
      expect(searchReport.unknownRenderers, isEmpty);
    });

    test('flags unknown renderers, page types, video types, and browseIds', () {
      final payload = {
        'contents': {
          'musicResponsiveListItemRenderer': {
            'navigationEndpoint': {
              'browseEndpoint': {
                'browseId': 'FEmusic_new_feature',
                'pageType': 'MUSIC_PAGE_TYPE_NEW_FOO',
              },
            },
            'musicVideoType': 'MUSIC_VIDEO_TYPE_NEW_BAR',
          },
          'musicBrandNewExperimentalRenderer': {
            'browseId': 'FEmusic_home',
            'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
            'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
          },
        },
      };

      final report = inspectInnertubeSchema(payload);
      expect(
        report.unknownRenderers,
        equals({'musicBrandNewExperimentalRenderer'}),
      );
      expect(report.unknownPageTypes, equals({'MUSIC_PAGE_TYPE_NEW_FOO'}));
      expect(
        report.unknownMusicVideoTypes,
        equals({'MUSIC_VIDEO_TYPE_NEW_BAR'}),
      );
      expect(report.unknownFeBrowseIds, equals({'FEmusic_new_feature'}));

      final summary = report.formatSummary();
      expect(summary, contains('musicBrandNewExperimentalRenderer'));
      expect(summary, contains('MUSIC_PAGE_TYPE_NEW_FOO'));
      expect(summary, contains('MUSIC_VIDEO_TYPE_NEW_BAR'));
      expect(summary, contains('FEmusic_new_feature'));
    });
  });

  group('sanitizeInnertubeJson', () {
    test(
      'drops tracking noise, redacts PII, and preserves frameworkUpdates',
      () {
        final raw = {
          'responseContext': {'serviceTrackingParams': []},
          'trackingParams': 'abc',
          'clickTrackingParams': 'def',
          'loggingContext': {'vssLoggingContext': {}},
          'serializedShareEntity': 'share123',
          'visitorData': 'SECRET_VISITOR',
          'email': 'alice@example.com',
          'accountName': 'Alice Doe',
          'channelHandle': '@alicedoe',
          'datasyncId': '12345||',
          'userSessionId': '67890',
          'delegatedSessionId': '99999',
          'authorization': 'SAPISIDHASH 123',
          'cookie': 'LOGIN_INFO=secret',
          'contents': {
            'title': {
              'runs': [
                {'text': 'Contact bob@example.org for info'},
              ],
            },
            'videoId': 'dQw4w9WgXcQ',
          },
          'frameworkUpdates': {
            'entityBatchUpdate': {
              'mutations': [
                {
                  'payload': {
                    'likeStatusEntity': {'likeStatus': 'LIKE'},
                  },
                },
              ],
            },
          },
        };

        final sanitized = sanitizeInnertubeJson(raw) as Map<String, dynamic>;
        expect(sanitized.containsKey('responseContext'), isFalse);
        expect(sanitized.containsKey('trackingParams'), isFalse);
        expect(sanitized.containsKey('clickTrackingParams'), isFalse);
        expect(sanitized.containsKey('loggingContext'), isFalse);
        expect(sanitized.containsKey('serializedShareEntity'), isFalse);

        for (final key in const [
          'visitorData',
          'email',
          'accountName',
          'channelHandle',
          'datasyncId',
          'userSessionId',
          'delegatedSessionId',
          'authorization',
          'cookie',
        ]) {
          expect(sanitized[key], equals('<REDACTED>'), reason: 'key: $key');
        }

        final runs = sanitized['contents']['title']['runs'] as List;
        expect(runs.first['text'], equals('Contact <REDACTED> for info'));
        expect(sanitized['contents']['videoId'], equals('dQw4w9WgXcQ'));
        expect(sanitized['frameworkUpdates'], isNotNull);
      },
    );
  });
}
