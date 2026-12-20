import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:test/test.dart';

Map<String, dynamic> _column(List<dynamic> runs) => {
  'musicResponsiveListItemFlexColumnRenderer': {
    'text': {'runs': runs},
  },
};

Map<String, dynamic> _localizedSongRow() => {
  'overlay': {
    'musicItemThumbnailOverlayRenderer': {
      'content': {
        'musicPlayButtonRenderer': {
          'playNavigationEndpoint': {
            'watchEndpoint': {
              'videoId': 'SS0HmeaLBOg',
              'watchEndpointMusicSupportedConfigs': {
                'watchEndpointMusicConfig': {
                  'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
                },
              },
            },
          },
        },
      },
    },
  },
  'flexColumns': [
    _column([
      {
        'text': 'Lily Was Here',
        'navigationEndpoint': {
          'watchEndpoint': {
            'videoId': 'SS0HmeaLBOg',
            'watchEndpointMusicSupportedConfigs': {
              'watchEndpointMusicConfig': {
                'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
              },
            },
          },
        },
      },
    ]),
    _column([
      {'text': 'Brano'},
      {'text': ' • '},
      {'text': '5:24'},
    ]),
  ],
  'menu': {
    'menuRenderer': {
      'items': [
        {
          'menuNavigationItemRenderer': {
            'navigationEndpoint': {
              'browseEndpoint': {
                'browseId': 'MPREb_tym0hvpB8TN',
                'browseEndpointContextSupportedConfigs': {
                  'browseEndpointContextMusicConfig': {
                    'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
                  },
                },
              },
            },
          },
        },
        {
          'menuNavigationItemRenderer': {
            'navigationEndpoint': {
              'browseEndpoint': {
                'browseId': 'MPTCSS0HmeaLBOg',
                'browseEndpointContextSupportedConfigs': {
                  'browseEndpointContextMusicConfig': {
                    'pageType': 'MUSIC_PAGE_TYPE_TRACK_CREDITS',
                  },
                },
              },
            },
          },
        },
      ],
    },
  },
  'playlistItemData': {'videoId': 'SS0HmeaLBOg'},
};

Map<String, dynamic> _localizedAlbumRow() => {
  'navigationEndpoint': {
    'browseEndpoint': {
      'browseId': 'MPREb_I05KipgWDLu',
      'browseEndpointContextSupportedConfigs': {
        'browseEndpointContextMusicConfig': {
          'pageType': 'MUSIC_PAGE_TYPE_ALBUM',
        },
      },
    },
  },
  'flexColumns': [
    _column([
      {'text': 'Saxuality'},
    ]),
    _column([
      {'text': 'Álbum'},
      {'text': ' • '},
      {'text': 'Candy Dulfer'},
    ]),
  ],
};

void main() {
  group('localized search rows', () {
    test('localized song label routes to SongDetailed, not menu album', () {
      final parsed = SearchParser.parse(_localizedSongRow());

      expect(parsed, isA<SongDetailed>());
      final song = parsed as SongDetailed;
      expect(song.name, 'Lily Was Here');
      expect(song.videoId, 'SS0HmeaLBOg');
      expect(song.album, isNull);
    });

    test('localized album label with browse endpoint keeps album id', () {
      final parsed = SearchParser.parse(_localizedAlbumRow());

      expect(parsed, isA<AlbumDetailed>());
      final album = parsed as AlbumDetailed;
      expect(album.name, 'Saxuality');
      expect(album.albumId, 'MPREb_I05KipgWDLu');
    });
  });
}
