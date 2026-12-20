import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

dynamic _fixture(String name) {
  return jsonDecode(File('test/fixtures/$name').readAsStringSync());
}

List<dynamic> _searchRows(String fixture) {
  final raw = _fixture(fixture) as Map<String, dynamic>;
  return (raw['contents'] as List)
      .map((entry) => (entry as Map)['musicResponsiveListItemRenderer'])
      .whereType<Map>()
      .toList();
}

void main() {
  group('Search top result', () {
    test('parses musicCardShelfRenderer into top result and card rows', () {
      final raw = _fixture('search_top_result_daft_punk.json');
      final parsed = SearchParser.parseSearchResults(raw, limit: 5);

      expect(parsed.hasTopResult, isTrue);
      final top = parsed.topResult!;
      expect(top.subtitle, 'Artist • 75.3M monthly audience');

      final artist = top.result as ArtistDetailed;
      expect(artist.artistId, 'UCRr1xG_2WIDs18a6cIiCxeA');
      expect(artist.name, 'Daft Punk');
      expect(artist.monthlyListeners, '75.3M monthly audience');
      expect(artist.thumbnails, isNotEmpty);

      expect(top.items, hasLength(3));
      expect(top.items, everyElement(isA<SongDetailed>()));
      final firstSong = top.items.first as SongDetailed;
      expect(firstSong.name, 'Instant Crush (feat. Julian Casablancas)');
      expect(firstSong.videoId, 'khnokW3Mw24');
      expect(firstSong.duration, 338);
      expect(firstSong.playCount, '1.2B plays');

      expect(parsed.results, hasLength(2));
      final playlist = parsed.results.whereType<PlaylistDetailed>().single;
      expect(playlist.name, 'Best Of Daft Punk');
      expect(playlist.playlistId, 'PLdXJrX9OsbOVq2TKvUc3xGUp2Rm8nTUVh');
      final song = parsed.results.whereType<SongDetailed>().single;
      expect(song.name, 'Aerodynamic');
      expect(song.videoId, isNotEmpty);
    });

    test('parses album top result with album id, artist, and playlist id', () {
      final raw = _fixture('search_top_result_album.json');
      final parsed = SearchParser.parseSearchResults(raw, limit: 1);

      expect(parsed.hasTopResult, isTrue);
      final album = parsed.topResult!.result as AlbumDetailed;
      expect(album.name, 'Random Access Memories');
      expect(album.albumId, 'MPREb_K8qWMWVqXGi');
      expect(album.playlistId, 'OLAK5uy_kNhM2yaBTOVwrcZJepB1C9P3-n5_Sfy5c');
      expect(album.artists.first.name, 'Daft Punk');
      expect(album.artists.first.artistId, 'UCRr1xG_2WIDs18a6cIiCxeA');
      expect(album.year, 2013);
    });

    test('preserves explicit badge on a song top result', () {
      final raw = _fixture('search_top_result_explicit_song.json');
      final parsed = SearchParser.parseSearchResults(raw, limit: 1);

      final song = parsed.topResult!.result as SongDetailed;
      expect(song.name, 'Kill You');
      expect(song.isExplicit, isTrue);
      expect(song.artists.first.name, 'Eminem');
      expect(song.duration, 265);
    });

    test('parses video top result view count, duration, and artists', () {
      final raw = _fixture('search_top_result_video.json');
      final parsed = SearchParser.parseSearchResults(raw, limit: 1);

      final video = parsed.topResult!.result as VideoDetailed;
      expect(
        video.name,
        'Get Lucky (Official Audio) (feat. Pharrell Williams & Nile Rodgers)',
      );
      expect(video.videoId, '5NV6Rdv1a3I');
      expect(video.viewCount, '889M views');
      expect(video.duration, 249);
      expect(video.artists.first.name, 'Daft Punk');
    });

    test('parses playlist top result with creator and playlist id', () {
      final raw = _fixture('search_top_result_playlist.json');
      final parsed = SearchParser.parseSearchResults(raw, limit: 1);

      expect(parsed.hasTopResult, isTrue);
      final top = parsed.topResult!;
      expect(top.subtitle, 'Playlist • misterepicpants');
      final playlist = top.result as PlaylistDetailed;
      expect(playlist.name, 'Best Of Daft Punk');
      expect(playlist.playlistId, 'PLdXJrX9OsbOVq2TKvUc3xGUp2Rm8nTUVh');
      expect(playlist.artists.first.name, 'misterepicpants');
      expect(playlist.artists.first.artistId, 'UC8TvRAUfEhL4LtWN9o1l60w');
    });

    test('respects regular result limit and ignores empty payloads', () {
      final raw = _fixture('search_top_result_daft_punk.json');
      final limited = SearchParser.parseSearchResults(raw, limit: 1);
      expect(limited.topResult, isNotNull);
      expect(limited.results, hasLength(1));

      final empty = SearchParser.parseSearchResults({});
      expect(empty.topResult, isNull);
      expect(empty.results, isEmpty);
      expect(empty.hasTopResult, isFalse);
      expect(SearchParser.parseTopResult(null), isNull);
    });

    test('YTMusic.searchWithTopResult posts a general search', () async {
      final fixtureBody = File(
        'test/fixtures/search_top_result_daft_punk.json',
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

      final res = await yt.searchWithTopResult('daft punk', limit: 1);
      expect(sentUri?.path, contains('/search'));
      expect(sentBody?['query'], 'daft punk');
      expect(sentBody?.containsKey('params'), isFalse);
      expect(res.topResult?.result, isA<ArtistDetailed>());
      expect(res.results, hasLength(1));
    });
  });

  group('Playlist search filters', () {
    test('community and featured search params match the filter chips', () {
      expect(
        searchParamsCommunityPlaylists,
        'EgeKAQQoAEABagwQDhAKEAMQBBAJEAU%3D',
      );
      expect(
        searchParamsFeaturedPlaylists,
        'EgeKAQQoADgBagwQDhAKEAMQBBAJEAU%3D',
      );
    });

    test(
      'YTMusic search methods forward params and parse filtered playlists',
      () async {
        final communityBody = File(
          'test/fixtures/search_playlist_rows.json',
        ).readAsStringSync();
        final featuredBody = File(
          'test/fixtures/search_featured_playlist_rows.json',
        ).readAsStringSync();
        final sentBodies = <Map<String, dynamic>>[];

        final mockClient = MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          sentBodies.add(body);
          final fixtureBody = body['params'] == searchParamsFeaturedPlaylists
              ? featuredBody
              : communityBody;
          return http.Response(
            fixtureBody,
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final yt = YTMusic.withClient(httpClient: mockClient);
        await yt.initialize(ytMusicHomeRawHtml: '<html></html>');

        final community = await yt.searchCommunityPlaylists(
          'daft punk',
          limit: 2,
        );
        final featured = await yt.searchFeaturedPlaylists(
          'daft punk',
          limit: 2,
        );

        expect(sentBodies, hasLength(2));
        expect(sentBodies[0]['params'], equals(searchParamsCommunityPlaylists));
        expect(sentBodies[1]['params'], equals(searchParamsFeaturedPlaylists));
        expect(community, hasLength(2));
        expect(featured, hasLength(2));
        expect(community.first.name, 'Best Of Daft Punk');
        expect(
          community.first.playlistId,
          'PLdXJrX9OsbOVq2TKvUc3xGUp2Rm8nTUVh',
        );
        expect(community.first.artists.first.name, 'misterepicpants');
        expect(community.last.name, 'Daft Punk Greatest Hits');
        expect(community.last.playlistId, 'PL5A-FXHBxgj3Gfluaje-MuhXC5iBsZF5w');
        expect(community.last.artists.first.name, 'Brandon G');

        expect(featured.first.name, 'Presenting Daft Punk');
        expect(
          featured.first.playlistId,
          'RDCLAK5uy_n20FRYQXNt1p1wS55Nj2r14IouO5weaYU',
        );
        expect(featured.first.artists.first.name, 'YouTube Music');
        expect(featured.last.name, 'Best Of French Touch');
        expect(featured.last.artists.first.name, 'YouTube Music');
      },
    );

    test(
      'filtered playlist fixture resolves creators without Playlist prefix',
      () {
        final rows = _searchRows('search_featured_playlist_rows.json');
        expect(rows, hasLength(3));
        final parsed = rows.map(PlaylistParser.parseSearchResult).toList();
        expect(
          parsed.map((playlist) => playlist.artists.first.name),
          everyElement('YouTube Music'),
        );
        expect(
          parsed.map((playlist) => playlist.playlistId),
          everyElement(isNotEmpty),
        );
      },
    );
  });
}
