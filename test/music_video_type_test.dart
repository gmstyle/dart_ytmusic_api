import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:test/test.dart';

dynamic _fixture(String name) =>
    json.decode(File('test/fixtures/$name').readAsStringSync());

Map<String, dynamic> _playlistRow({
  required String videoId,
  required String title,
  String? musicVideoType,
}) {
  return {
    'playlistItemData': {'videoId': videoId},
    if (musicVideoType != null)
      'overlay': {
        'musicItemThumbnailOverlayRenderer': {
          'content': {
            'musicPlayButtonRenderer': {
              'playNavigationEndpoint': {
                'watchEndpoint': {
                  'videoId': videoId,
                  'watchEndpointMusicSupportedConfigs': {
                    'watchEndpointMusicConfig': {
                      'musicVideoType': musicVideoType,
                    },
                  },
                },
              },
            },
          },
        },
      },
    'flexColumns': [
      {
        'musicResponsiveListItemFlexColumnRenderer': {
          'text': {
            'runs': [
              {'text': title},
            ],
          },
        },
      },
      {
        'musicResponsiveListItemFlexColumnRenderer': {
          'text': {
            'runs': [
              {'text': 'Artist Name'},
            ],
          },
        },
      },
    ],
    'fixedColumns': [
      {
        'musicResponsiveListItemFlexColumnRenderer': {
          'text': {
            'runs': [
              {'text': '3:30'},
            ],
          },
        },
      },
    ],
    'thumbnails': <dynamic>[],
  };
}

void main() {
  group('isMusicVideoType', () {
    test('returns true for video types and false for audio/non-video', () {
      expect(isMusicVideoType('MUSIC_VIDEO_TYPE_OMV'), isTrue);
      expect(isMusicVideoType('MUSIC_VIDEO_TYPE_UGC'), isTrue);
      expect(
        isMusicVideoType('MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC'),
        isTrue,
      );

      expect(isMusicVideoType('MUSIC_VIDEO_TYPE_ATV'), isFalse);
      expect(isMusicVideoType('MUSIC_VIDEO_TYPE_PODCAST_EPISODE'), isFalse);
      expect(
        isMusicVideoType('MUSIC_VIDEO_TYPE_PRIVATELY_OWNED_TRACK'),
        isFalse,
      );
      expect(isMusicVideoType(null), isFalse);
      expect(isMusicVideoType(''), isFalse);
    });
  });

  group('VideoParser.parsePlaylistVideo', () {
    test('classifies MUSIC_VIDEO_TYPE_ATV as SONG', () {
      final item = _playlistRow(
        videoId: 'aaaaaaaaaaa',
        title: 'Audio Track',
        musicVideoType: 'MUSIC_VIDEO_TYPE_ATV',
      );
      final parsed = VideoParser.parsePlaylistVideo(item);
      expect(parsed, isNotNull);
      expect(parsed!.type, 'SONG');
      expect(parsed.musicVideoType, 'MUSIC_VIDEO_TYPE_ATV');
    });

    test('classifies OMV and UGC as VIDEO', () {
      final omv = VideoParser.parsePlaylistVideo(
        _playlistRow(
          videoId: 'bbbbbbbbbbb',
          title: 'Official MV',
          musicVideoType: 'MUSIC_VIDEO_TYPE_OMV',
        ),
      );
      expect(omv!.type, 'VIDEO');
      expect(omv.musicVideoType, 'MUSIC_VIDEO_TYPE_OMV');

      final ugc = VideoParser.parsePlaylistVideo(
        _playlistRow(
          videoId: 'ccccccccccc',
          title: 'Live Clip',
          musicVideoType: 'MUSIC_VIDEO_TYPE_UGC',
        ),
      );
      expect(ugc!.type, 'VIDEO');
      expect(ugc.musicVideoType, 'MUSIC_VIDEO_TYPE_UGC');
    });

    test('falls back to VIDEO when musicVideoType is absent', () {
      final parsed = VideoParser.parsePlaylistVideo(
        _playlistRow(videoId: 'ddddddddddd', title: 'Legacy Row'),
      );
      expect(parsed!.type, 'VIDEO');
      expect(parsed.musicVideoType, isNull);
    });
  });

  group('SongParser', () {
    test('SongParser.parse derives type from videoDetails.musicVideoType', () {
      final omv = SongParser.parse({
        'videoDetails': {
          'videoId': 'dO6sDRP-aOM',
          'title': 'ANTIDROGA',
          'lengthSeconds': '180',
          'musicVideoType': 'MUSIC_VIDEO_TYPE_OMV',
          'thumbnails': <dynamic>[],
        },
        'author': 'Emma',
        'streamingData': {
          'formats': <dynamic>[],
          'adaptiveFormats': <dynamic>[],
        },
      });
      expect(omv.type, 'VIDEO');
      expect(omv.musicVideoType, 'MUSIC_VIDEO_TYPE_OMV');

      final atv = SongParser.parse({
        'videoDetails': {
          'videoId': 'noOdrqwqft0',
          'title': 'ANTIDROGA',
          'lengthSeconds': '180',
          'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
          'thumbnails': <dynamic>[],
        },
        'author': 'Emma',
        'streamingData': {
          'formats': <dynamic>[],
          'adaptiveFormats': <dynamic>[],
        },
      });
      expect(atv.type, 'SONG');
      expect(atv.musicVideoType, 'MUSIC_VIDEO_TYPE_ATV');

      final fallbackFromNext = SongParser.parse({
        'videoDetails': {
          'videoId': 'dO6sDRP-aOM',
          'title': 'ANTIDROGA',
          'lengthSeconds': '180',
          'thumbnails': <dynamic>[],
        },
        'author': 'Emma',
        'streamingData': {
          'formats': <dynamic>[],
          'adaptiveFormats': <dynamic>[],
        },
      }, musicVideoType: 'MUSIC_VIDEO_TYPE_OMV');
      expect(fallbackFromNext.type, 'VIDEO');
      expect(fallbackFromNext.musicVideoType, 'MUSIC_VIDEO_TYPE_OMV');
    });

    test('parseAlbumSong reads OMV musicVideoType from fixture', () {
      final fixture = _fixture('album_antidroga_header_and_track.json');
      final track = SongParser.parseAlbumSong(
        fixture['track'],
        [ArtistBasic(name: 'Emma')],
        AlbumBasic(albumId: 'MPREb_L3vxjEHJMsL', name: 'ANTIDROGA'),
        const [],
      );
      expect(track.musicVideoType, 'MUSIC_VIDEO_TYPE_OMV');
      expect(track.type, 'VIDEO');
    });

    test('parseSearchResult reads ATV musicVideoType from fixture', () {
      final wrapped = _fixture('search_song_antidroga.json');
      final song = SongParser.parseSearchResult(
        wrapped['musicResponsiveListItemRenderer'],
      );
      expect(song.musicVideoType, 'MUSIC_VIDEO_TYPE_ATV');
      expect(song.type, 'SONG');
    });
  });

  group('WatchParser', () {
    test('parseWatchTrack reads ATV from next_tracks_sample fixture', () {
      final tracks = (_fixture('next_tracks_sample.json') as List)
          .map(WatchParser.parseWatchTrack)
          .whereType<WatchTrack>()
          .toList();
      expect(tracks, isNotEmpty);
      expect(tracks.first.musicVideoType, 'MUSIC_VIDEO_TYPE_ATV');
      expect(isMusicVideoType(tracks.first.musicVideoType), isFalse);
    });

    test(
      'parseWatchPlaylist preserves musicVideoType on wrapped track and counterpart',
      () {
        final contents = [
          {
            'playlistPanelVideoWrapperRenderer': {
              'primaryRenderer': {
                'playlistPanelVideoRenderer': {
                  'videoId': 'primary1111',
                  'title': {
                    'runs': [
                      {'text': 'Song Track'},
                    ],
                  },
                  'navigationEndpoint': {
                    'watchEndpoint': {
                      'videoId': 'primary1111',
                      'watchEndpointMusicSupportedConfigs': {
                        'watchEndpointMusicConfig': {
                          'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
                        },
                      },
                    },
                  },
                },
              },
              'counterpart': [
                {
                  'counterpartRenderer': {
                    'playlistPanelVideoRenderer': {
                      'videoId': 'counter1111',
                      'title': {
                        'runs': [
                          {'text': 'Official Video'},
                        ],
                      },
                      'navigationEndpoint': {
                        'watchEndpoint': {
                          'videoId': 'counter1111',
                          'watchEndpointMusicSupportedConfigs': {
                            'watchEndpointMusicConfig': {
                              'musicVideoType': 'MUSIC_VIDEO_TYPE_OMV',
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
        ];

        final tracks = WatchParser.parseWatchPlaylist(contents);
        expect(tracks, hasLength(1));
        expect(tracks.first.musicVideoType, 'MUSIC_VIDEO_TYPE_ATV');
        expect(
          tracks.first.counterpart?.musicVideoType,
          'MUSIC_VIDEO_TYPE_OMV',
        );
      },
    );
  });
}
