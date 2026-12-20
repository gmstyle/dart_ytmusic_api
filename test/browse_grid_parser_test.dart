import 'dart:convert';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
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
