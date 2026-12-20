import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:test/test.dart';

dynamic _fixture(String name) {
  return jsonDecode(File('test/fixtures/$name').readAsStringSync());
}

void main() {
  group('Album secondSubtitle metadata', () {
    test('parses track count and human-readable duration', () {
      final raw = _fixture('album_header_second_subtitle.json');
      final album = AlbumParser.parse(raw, 'MPREb_4pL8gzRtw1p');

      expect(album.secondSubtitle, '19 songs • 1 hour, 17 minutes');
      expect(album.trackCount, 19);
      expect(album.durationSeconds, 4620);
      expect(album.songs, hasLength(1));
    });

    test('supports compact secondSubtitle fixtures and minute/second text', () {
      final raw = _fixture('album_antidroga_header_and_track.json');
      final text = AlbumParser.parseSecondSubtitleText(
        raw['header']['secondSubtitle'],
      );
      expect(text, '1 song • 3 minutes, 20 seconds');
      expect(AlbumParser.parseTrackCount(text), 1);
      expect(AlbumParser.parseSecondSubtitleDuration(text), 200);
      expect(AlbumParser.parseTrackCount(null), isNull);
      expect(AlbumParser.parseSecondSubtitleDuration('19 songs'), isNull);
    });

    test('parses localized hour/minute secondSubtitles', () {
      const subtitles = [
        '19 songs • 1 hour, 17 minutes',
        '19 brani • 1 ora e 17 minuti',
        '19 Songs • 1 Stunde, 17 Minuten',
        '19 titres • 1 heure et 17 minutes',
        '19 canciones • 1 hora y 17 minutos',
        '19 músicas • 1 hora e 17 minutos',
        '19 nummers • 1 uur en 17 minuten',
        '19 utworów • 1 godzina i 17 minut',
        '19 треков • 1 час 17 минут',
        '19 şarkı • 1 saat 17 dakika',
        '19 låtar • 1 timme, 17 minuter',
      ];
      for (final subtitle in subtitles) {
        expect(
          AlbumParser.parseSecondSubtitleDuration(subtitle),
          4620,
          reason: subtitle,
        );
      }

      expect(
        AlbumParser.parseSecondSubtitleDuration('1 Std. 2 Min. 3 Sek.'),
        3723,
      );
      expect(AlbumParser.parseSecondSubtitleDuration('19 músicas'), isNull);
    });

    test('parses localized Italian album header metadata', () {
      final source = File('test/fixtures/album_header_second_subtitle.json')
          .readAsStringSync()
          .replaceAll('"19 songs"', '"19 brani"')
          .replaceAll('"1 hour, 17 minutes"', '"1 ora e 17 minuti"');
      final raw = jsonDecode(source);
      final album = AlbumParser.parse(raw, 'MPREb_4pL8gzRtw1p');

      expect(album.secondSubtitle, '19 brani • 1 ora e 17 minuti');
      expect(album.trackCount, 19);
      expect(album.durationSeconds, 4620);
      expect(
        AlbumParser.parseSecondSubtitleDuration('1 minuto e 1 secondo'),
        61,
      );
    });

    test('AlbumFull round-trips new metadata fields', () {
      final album = AlbumFull(
        type: 'ALBUM',
        albumId: 'MPREb_X',
        playlistId: 'OLAK5uy_X',
        name: 'Album X',
        thumbnails: const [],
        songs: const [],
        relatedReleases: const [],
        secondSubtitle: '2 songs • 1 hour, 2 minutes',
        trackCount: 2,
        durationSeconds: 3720,
      );
      final copy = AlbumFull.fromMap({
        'type': album.type,
        'albumId': album.albumId,
        'playlistId': album.playlistId,
        'name': album.name,
        'thumbnails': <dynamic>[],
        'songs': <dynamic>[],
        'relatedReleases': <dynamic>[],
        'secondSubtitle': album.secondSubtitle,
        'trackCount': album.trackCount,
        'durationSeconds': album.durationSeconds,
      });
      expect(copy.secondSubtitle, album.secondSubtitle);
      expect(copy.trackCount, 2);
      expect(copy.durationSeconds, 3720);
    });
  });
}
