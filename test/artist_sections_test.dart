import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:test/test.dart';

dynamic _fixture(String name) {
  return jsonDecode(File('test/fixtures/$name').readAsStringSync());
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

    test(
      'extracts subscription channelId distinct from artistId and falls back to unsubscribeEndpoint',
      () {
        final directRaw = _fixture('artist_sections_mariah.json');
        final direct = ArtistParser.parse(
          directRaw,
          'UCKRnq8aBOCanYlffje7HyvA',
        );
        expect(direct.channelId, 'UCurpiDXSkcUbgdMwHNZkrCg');
        expect(direct.channelId, isNot(direct.artistId));

        final fallbackRaw = {
          'header': {
            'title': {'text': 'Fallback Artist'},
            'subscriptionButton': {
              'subscribeButtonRenderer': {
                'subscribed': true,
                'serviceEndpoints': [
                  {
                    'signalServiceEndpoint': {
                      'actions': [
                        {
                          'openPopupAction': {
                            'popup': {
                              'confirmDialogRenderer': {
                                'confirmButton': {
                                  'buttonRenderer': {
                                    'serviceEndpoint': {
                                      'unsubscribeEndpoint': {
                                        'channelIds': ['UC_fallback_oac'],
                                      },
                                    },
                                  },
                                },
                              },
                            },
                          },
                        },
                      ],
                    },
                  },
                ],
              },
            },
          },
        };
        final fallback = ArtistParser.parse(fallbackRaw, 'UC_browse_id');
        expect(fallback.channelId, 'UC_fallback_oac');
        expect(fallback.isSubscribed, isTrue);
      },
    );
  });
}
