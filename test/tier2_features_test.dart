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

String? _carouselTitle(dynamic entry) {
  if (entry is! Map) return null;
  final renderer = entry['musicCarouselShelfRenderer'];
  if (renderer is! Map) return null;
  final header = renderer['header'];
  if (header is! Map) return null;
  final basicHeader = header['musicCarouselShelfBasicHeaderRenderer'];
  if (basicHeader is! Map) return null;
  final title = basicHeader['title'];
  if (title is! Map) return null;
  final runs = title['runs'];
  if (runs is! List || runs.isEmpty) return null;
  final first = runs.first;
  return first is Map ? first['text']?.toString() : null;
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

  group('Artist sections and discography links', () {
    test('exposes dedicated sections without breaking merged fields', () {
      final raw = _fixture('artist_sections_mariah.json');
      final artist = ArtistParser.parse(raw, 'UCKRnq8aBOCanYlffje7HyvA');

      expect(artist.name, 'Mariah Carey');

      expect(artist.livePerformances, hasLength(2));
      expect(
        artist.livePerformances.first.name,
        'Without You (From Mariah Carey (Live))',
      );
      expect(artist.livePerformances.first.videoId, 's7PvYLtKynM');
      // Legacy merged carousel: Videos + Live performances.
      expect(artist.topVideos, hasLength(4));

      expect(artist.playlistsByArtist, hasLength(2));
      expect(
        artist.playlistsByArtist.first.name,
        'Mariah Carey: Glitter (25th Anniversary Edition)',
      );
      expect(artist.playlistsByArtist.first.playlistId, 'VLPLGKflT-9QZ7w');
      // Legacy merged carousel: Featured on + Playlists by.
      expect(artist.featuredOn, hasLength(4));
    });

    test('parses localized artist carousel titles', () {
      final source = File('test/fixtures/artist_sections_mariah.json')
          .readAsStringSync()
          .replaceAll('"Album"', '"Album"')
          .replaceAll('"Albums"', '"Album"')
          .replaceAll('"Singles & EPs"', '"Singoli ed EP"')
          .replaceAll('"Videos"', '"Video"')
          .replaceAll('"Live performances"', '"Performance live"')
          .replaceAll('"Featured on"', '"In primo piano"')
          .replaceAll(
            '"Playlists by Mariah Carey"',
            '"Playlist di Mariah Carey"',
          );
      final raw = jsonDecode(source);
      final artist = ArtistParser.parse(raw, 'UCKRnq8aBOCanYlffje7HyvA');

      expect(artist.topAlbums, isNotEmpty);
      expect(artist.topSingles, isNotEmpty);
      expect(artist.topVideos, hasLength(4));
      expect(artist.livePerformances, hasLength(2));
      expect(artist.playlistsByArtist, hasLength(2));
      expect(artist.featuredOn, hasLength(4));
      expect(artist.albumsMore?.title, 'Album');
      expect(artist.singlesMore?.title, 'Singoli ed EP');
      expect(artist.videosMore?.title, 'Video');
      expect(artist.livePerformancesMore?.title, 'Performance live');
      expect(artist.playlistsByArtistMore?.title, 'Playlist di Mariah Carey');
    });

    test('classifies artist carousels independently of localized titles', () {
      final source = File('test/fixtures/artist_sections_mariah.json')
          .readAsStringSync()
          .replaceAll('"Albums"', '"Section 1"')
          .replaceAll('"Singles & EPs"', '"Section 2"')
          .replaceAll('"Videos"', '"Section 3"')
          .replaceAll('"Live performances"', '"Section 4"')
          .replaceAll('"Featured on"', '"Section 5"')
          .replaceAll('"Playlists by Mariah Carey"', '"Section 6"');
      final raw = jsonDecode(source);
      final artist = ArtistParser.parse(raw, 'UCKRnq8aBOCanYlffje7HyvA');

      expect(artist.topAlbums, isNotEmpty);
      expect(artist.topSingles, isNotEmpty);
      expect(artist.topVideos, hasLength(4));
      expect(artist.livePerformances, hasLength(2));
      expect(artist.playlistsByArtist, hasLength(2));
      expect(artist.featuredOn, hasLength(4));
      expect(artist.albumsMore?.title, 'Section 1');
      expect(artist.singlesMore?.title, 'Section 2');
      expect(artist.videosMore?.title, 'Section 3');
      expect(artist.livePerformancesMore?.title, 'Section 4');
      expect(artist.playlistsByArtistMore?.title, 'Section 6');
    });

    test('parses carousel More browse links', () {
      final raw = _fixture('artist_sections_mariah.json');
      final artist = ArtistParser.parse(raw, 'UCKRnq8aBOCanYlffje7HyvA');

      final albumsMore = artist.albumsMore;
      expect(albumsMore, isNotNull);
      expect(albumsMore!.title, 'Albums');
      expect(albumsMore.browseId, 'MPADUCKRnq8aBOCanYlffje7HyvA');
      expect(albumsMore.params, 'ggMIegYIARoCAQI%3D');
      expect(albumsMore.pageType, 'MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY');

      final singlesMore = artist.singlesMore;
      expect(singlesMore, isNotNull);
      expect(singlesMore!.title, 'Singles & EPs');
      expect(singlesMore.browseId, 'MPADUCKRnq8aBOCanYlffje7HyvA');
      expect(singlesMore.params, 'ggMIegYIAhoCAQI%3D');
      expect(singlesMore.pageType, 'MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY');

      expect(artist.videosMore?.pageType, 'MUSIC_PAGE_TYPE_PLAYLIST');
      expect(artist.livePerformancesMore, isNotNull);
      expect(artist.playlistsByArtistMore, isNotNull);

      final copy = ArtistBrowseMore.fromMap(albumsMore.toMap());
      expect(copy.title, albumsMore.title);
      expect(copy.browseId, albumsMore.browseId);
      expect(copy.params, albumsMore.params);
      expect(copy.pageType, albumsMore.pageType);
    });

    test(
      'videosMore stays tied to Videos when live comes first or missing',
      () {
        final raw =
            _fixture('artist_sections_mariah.json') as Map<String, dynamic>;
        final contents = raw['contents'] as List<dynamic>;
        final liveIndex = contents.indexWhere(
          (entry) => _carouselTitle(entry) == 'Live performances',
        );
        expect(liveIndex, greaterThanOrEqualTo(0));
        final live = contents.removeAt(liveIndex);
        contents.insert(0, live);

        final reordered = ArtistParser.parse(raw, 'UCKRnq8aBOCanYlffje7HyvA');
        expect(reordered.videosMore?.title, 'Videos');
        expect(reordered.videosMore?.pageType, 'MUSIC_PAGE_TYPE_PLAYLIST');
        expect(reordered.livePerformancesMore?.title, 'Live performances');

        final withoutVideos =
            _fixture('artist_sections_mariah.json') as Map<String, dynamic>;
        (withoutVideos['contents'] as List<dynamic>).removeWhere(
          (entry) => _carouselTitle(entry) == 'Videos',
        );
        final noVideos = ArtistParser.parse(
          withoutVideos,
          'UCKRnq8aBOCanYlffje7HyvA',
        );
        expect(noVideos.videosMore, isNull);
        expect(noVideos.livePerformancesMore?.title, 'Live performances');
      },
    );

    test('parseCarouselMore falls back to the header title link', () {
      final carousel = {
        'header': {
          'musicCarouselShelfBasicHeaderRenderer': {
            'title': {
              'runs': [
                {
                  'text': 'Albums',
                  'navigationEndpoint': {
                    'browseEndpoint': {
                      'browseId': 'MPADtest',
                      'params': 'ggMIegYIARoCAQI%3D',
                      'browseEndpointContextSupportedConfigs': {
                        'browseEndpointContextMusicConfig': {
                          'pageType': 'MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY',
                        },
                      },
                    },
                  },
                },
              ],
            },
          },
        },
      };

      final more = ArtistParser.parseCarouselMore(carousel);
      expect(more, isNotNull);
      expect(more!.title, 'Albums');
      expect(more.browseId, 'MPADtest');
      expect(more.params, 'ggMIegYIARoCAQI%3D');
      expect(more.pageType, 'MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY');
    });

    test('ArtistFull.fromMap defaults new section fields when absent', () {
      final map = {
        'artistId': 'UC_X',
        'name': 'Artist X',
        'type': 'ARTIST',
        'thumbnails': <dynamic>[],
        'topSongs': <dynamic>[],
        'topAlbums': <dynamic>[],
        'topSingles': <dynamic>[],
        'topVideos': <dynamic>[],
        'featuredOn': <dynamic>[],
        'similarArtists': <dynamic>[],
      };
      final artist = ArtistFull.fromMap(map);
      expect(artist.livePerformances, isEmpty);
      expect(artist.playlistsByArtist, isEmpty);
      expect(artist.albumsMore, isNull);
      expect(artist.videosMore, isNull);
    });
  });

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

  group('Browse grid pages and section continuations', () {
    Map<String, dynamic> twoRowAlbum(String id, String name) => {
      'musicTwoRowItemRenderer': {
        'title': {
          'runs': [
            {
              'text': name,
              'navigationEndpoint': {
                'browseEndpoint': {
                  'browseId': id,
                  'browseEndpointContextSupportedConfigs': {
                    'browseEndpointContextMusicConfig': {
                      'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
                    },
                  },
                },
              },
            },
          ],
        },
        'subtitle': {
          'runs': [
            {'text': 'Artist'},
          ],
        },
        'thumbnailRenderer': {
          'musicThumbnailRenderer': {
            'thumbnail': {'thumbnails': <dynamic>[]},
          },
        },
      },
    };

    Map<String, dynamic> twoRowPlaylist(String id, String name) => {
      'musicTwoRowItemRenderer': {
        'title': {
          'runs': [
            {
              'text': name,
              'navigationEndpoint': {
                'browseEndpoint': {
                  'browseId': 'VL$id',
                  'browseEndpointContextSupportedConfigs': {
                    'browseEndpointContextMusicConfig': {
                      'pageType': 'MUSIC_PAGE_TYPE_PLAYLIST',
                    },
                  },
                },
              },
            },
          ],
        },
        'subtitle': {
          'runs': [
            {'text': 'Creator'},
          ],
        },
        'thumbnailRenderer': {
          'musicThumbnailRenderer': {
            'thumbnail': {'thumbnails': <dynamic>[]},
          },
        },
      },
    };

    test('Parser.parseHomeSection parses gridRenderer items', () {
      final section = Parser.parseHomeSection({
        'gridRenderer': {
          'header': {
            'gridHeaderRenderer': {
              'title': {
                'runs': [
                  {'text': 'Playlists by Artist'},
                ],
              },
            },
          },
          'items': [twoRowPlaylist('PL123', 'My Playlist')],
        },
      });

      expect(section.title, 'Playlists by Artist');
      final playlist = section.contents.single as PlaylistDetailed;
      expect(playlist.playlistId, 'PL123');
      expect(playlist.name, 'My Playlist');
    });

    test('BrowseChip.fromMap tolerates reload-endpoint chips', () {
      final chip = BrowseChip.fromMap({
        'chipCloudChipRenderer': {
          'text': {
            'runs': [
              {'text': 'Albums'},
            ],
          },
          'isSelected': true,
          'navigationEndpoint': {
            'browseSectionListReloadEndpoint': {
              'continuation': {
                'reloadContinuationData': {'continuation': 'chip_tok'},
              },
            },
          },
        },
      });

      expect(chip.title, 'Albums');
      expect(chip.params, '');
      expect(chip.isSelected, isTrue);
    });

    test(
      'getHome parses grid pages without following nested chip continuations',
      () async {
        final sentBodies = <Map<String, dynamic>>[];
        final mockClient = MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          sentBodies.add(body);
          return http.Response(
            jsonEncode({
              'contents': {
                'singleColumnBrowseResultsRenderer': {
                  'tabs': [
                    {
                      'tabRenderer': {
                        'content': {
                          'sectionListRenderer': {
                            'header': {
                              'chipCloudRenderer': {
                                'chips': [
                                  {
                                    'chipCloudChipRenderer': {
                                      'text': {
                                        'runs': [
                                          {'text': 'Albums'},
                                        ],
                                      },
                                      'isSelected': true,
                                      'navigationEndpoint': {
                                        'browseSectionListReloadEndpoint': {
                                          'continuation': {
                                            'reloadContinuationData': {
                                              'continuation': 'chip_tok',
                                            },
                                          },
                                        },
                                      },
                                    },
                                  },
                                ],
                              },
                            },
                            'contents': [
                              {
                                'gridRenderer': {
                                  'header': {
                                    'gridHeaderRenderer': {
                                      'title': {
                                        'runs': [
                                          {'text': 'Albums'},
                                        ],
                                      },
                                    },
                                  },
                                  'items': [
                                    twoRowAlbum('MPREb_1', 'First Album'),
                                  ],
                                },
                              },
                            ],
                          },
                        },
                      },
                    },
                  ],
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final yt = YTMusic.withClient(httpClient: mockClient);
        await yt.initialize(ytMusicHomeRawHtml: '<html></html>');

        final page = await yt.getHome(browseId: 'MPADtest', params: 'ggM%3D');

        expect(sentBodies, hasLength(1));
        expect(sentBodies.single['browseId'], 'MPADtest');
        expect(sentBodies.single['params'], 'ggM%3D');
        expect(page.chips.single.title, 'Albums');
        expect(page.chips.single.params, '');
        expect(page.sections, hasLength(1));
        final album = page.sections.single.contents.single as AlbumDetailed;
        expect(album.albumId, 'MPREb_1');
        expect(album.name, 'First Album');
      },
    );

    test('getHome follows section-list nextContinuationData pages', () async {
      final sentBodies = <Map<String, dynamic>>[];
      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sentBodies.add(body);
        final isContinuation = body.containsKey('continuation');
        final content = isContinuation
            ? {
                'continuationContents': {
                  'sectionListContinuation': {
                    'contents': [
                      {
                        'musicShelfRenderer': {
                          'contents': [
                            {
                              'musicResponsiveListItemRenderer': {
                                'playlistItemData': {'videoId': 'v_second'},
                                'flexColumns': [
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Second Song'},
                                            ],
                                          },
                                        },
                                  },
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Song'},
                                            ],
                                          },
                                        },
                                  },
                                ],
                              },
                            },
                          ],
                        },
                      },
                    ],
                  },
                },
              }
            : {
                'contents': {
                  'singleColumnBrowseResultsRenderer': {
                    'tabs': [
                      {
                        'tabRenderer': {
                          'content': {
                            'sectionListRenderer': {
                              'contents': [
                                {
                                  'musicShelfRenderer': {
                                    'contents': <dynamic>[],
                                  },
                                },
                              ],
                              'continuations': [
                                {
                                  'nextContinuationData': {
                                    'continuation': 'home_next',
                                  },
                                },
                              ],
                            },
                          },
                        },
                      },
                    ],
                  },
                },
              };
        return http.Response(
          jsonEncode(content),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final yt = YTMusic.withClient(httpClient: mockClient);
      await yt.initialize(ytMusicHomeRawHtml: '<html></html>');

      final page = await yt.getHome();

      expect(sentBodies, hasLength(2));
      expect(sentBodies[0]['browseId'], feMusicHome);
      expect(sentBodies[1]['continuation'], 'home_next');
      expect(page.sections, hasLength(2));
      final song = page.sections[1].contents.single as SongDetailed;
      expect(song.videoId, 'v_second');
      expect(song.name, 'Second Song');
    });
  });
}
