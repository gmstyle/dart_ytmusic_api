import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  group('SearchParser.parseSuggestions', () {
    test('parses text queries, artist, and songs from daft punk fixture', () {
      final raw = jsonDecode(
        File(
          'test/fixtures/search_suggestions_daft_punk.json',
        ).readAsStringSync(),
      );
      final result = SearchParser.parseSuggestions(raw);

      expect(result.queries, hasLength(6));
      expect(result.queries.first, equals('daft punk'));
      expect(result.hasItems, isTrue);

      final artist = result.items.whereType<ArtistDetailed>().first;
      expect(artist.name, equals('Daft Punk'));
      expect(artist.artistId, equals('UCRr1xG_2WIDs18a6cIiCxeA'));
      expect(artist.monthlyListeners, equals('75.3M monthly audience'));
      expect(artist.thumbnails, isNotEmpty);

      final songs = result.items.whereType<SongDetailed>().toList();
      expect(songs, isNotEmpty);
      final veridisQuo = songs.firstWhere((s) => s.name == 'Veridis Quo');
      expect(veridisQuo.videoId, equals('qe8Q7mjxjig'));
      expect(veridisQuo.artists, isNotEmpty);
      expect(veridisQuo.thumbnails, isNotEmpty);
      expect(veridisQuo.musicVideoType, equals('MUSIC_VIDEO_TYPE_ATV'));
    });

    test('parses album and video from album/video fixture', () {
      final raw = jsonDecode(
        File(
          'test/fixtures/search_suggestions_album_video.json',
        ).readAsStringSync(),
      );
      final result = SearchParser.parseSuggestions(raw);

      expect(result.queries, hasLength(6));
      final album = result.items.whereType<AlbumDetailed>().first;
      expect(album.name, equals('Random Access Memories'));
      expect(album.albumId, equals('MPREb_K8qWMWVqXGi'));

      final video = result.items.whereType<VideoDetailed>().first;
      expect(video.videoId, equals('5NV6Rdv1a3I'));
      expect(video.musicVideoType, equals('MUSIC_VIDEO_TYPE_OMV'));
    });

    test('returns empty result on missing or malformed payload', () {
      final empty = SearchParser.parseSuggestions({});
      expect(empty.queries, isEmpty);
      expect(empty.items, isEmpty);
      expect(empty.hasItems, isFalse);
      expect(SearchParser.parseSuggestions(null).queries, isEmpty);
    });
  });

  group('YTMusic.getRichSearchSuggestions', () {
    test('posts input query and parses combined suggestions result', () async {
      final fixtureBody = File(
        'test/fixtures/search_suggestions_daft_punk.json',
      ).readAsStringSync();
      Map<String, dynamic>? sentBody;
      Uri? sentUri;

      final mockClient = MockClient((request) async {
        sentUri = request.url;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          fixtureBody,
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final yt = YTMusic.withClient(httpClient: mockClient);
      await yt.initialize(ytMusicHomeRawHtml: '<html></html>');

      final res = await yt.getRichSearchSuggestions('daft punk');
      expect(sentUri?.path, contains('music/get_search_suggestions'));
      expect(sentBody?['input'], equals('daft punk'));
      expect(res.queries, isNotEmpty);
      expect(res.items, isNotEmpty);
    });
  });

  group('WatchParser.parseQueueChips', () {
    test('parses tuner chips and ignores header Save action chip', () {
      final raw = jsonDecode(
        File('test/fixtures/next_watch_chips.json').readAsStringSync(),
      );
      final chips = WatchParser.parseQueueChips(raw);

      expect(chips, hasLength(11));
      expect(chips.any((c) => c.title == 'Save'), isFalse);

      final allChip = chips.first;
      expect(allChip.title, equals('All'));
      expect(allChip.isSelected, isTrue);
      expect(allChip.playlistId, equals('RDAMVMfRyhqobl0sk'));
      expect(allChip.params, isNotNull);
      expect(allChip.uniqueId, equals('All'));

      final popular = chips.firstWhere((c) => c.title == 'Popular');
      expect(popular.isSelected, isFalse);
      expect(popular.playlistId, equals('RDATpYvfRyhqobl0sk'));
      expect(popular.params, isNotEmpty);
    });

    test('WatchQueueChip toMap / fromMap round-trip', () {
      const chip = WatchQueueChip(
        title: 'Discover',
        playlistId: 'RDATiXvfRyhqobl0sk',
        params: 'ggU2abc',
        isSelected: false,
        uniqueId: 'Discover',
      );
      final copy = WatchQueueChip.fromMap(chip.toMap());
      expect(copy.title, equals('Discover'));
      expect(copy.playlistId, equals('RDATiXvfRyhqobl0sk'));
      expect(copy.params, equals('ggU2abc'));
      expect(copy.isSelected, isFalse);
      expect(copy.uniqueId, equals('Discover'));
    });

    test(
      'YTMusic.getWatchPlaylist forwards params and exposes chips',
      () async {
        final fixtureBody = File(
          'test/fixtures/next_watch_chips.json',
        ).readAsStringSync();
        Map<String, dynamic>? sentBody;

        final mockClient = MockClient((request) async {
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            fixtureBody,
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final yt = YTMusic.withClient(httpClient: mockClient);
        await yt.initialize(ytMusicHomeRawHtml: '<html></html>');

        final res = await yt.getWatchPlaylist(
          videoId: 'fRyhqobl0sk',
          playlistId: 'RDATpYvfRyhqobl0sk',
          params: 'custom_tune_params',
        );

        expect(sentBody?['playlistId'], equals('RDATpYvfRyhqobl0sk'));
        expect(sentBody?['params'], equals('custom_tune_params'));
        expect(res.chips, hasLength(11));
        expect(res.tracks, isNotEmpty);
      },
    );
  });
}
