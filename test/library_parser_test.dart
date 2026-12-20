import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:test/test.dart';

void main() {
  group('LibraryParser.parsePage', () {
    test(
      'parses chips, deselect command, sort options, items, MPLA artists, and continuation',
      () {
        final raw = {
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
                                      {'text': 'Playlists'},
                                    ],
                                  },
                                  'isSelected': true,
                                  'navigationEndpoint': {
                                    'browseEndpoint': {
                                      'browseId': 'FEmusic_liked_playlists',
                                    },
                                  },
                                  'onDeselectedCommand': {
                                    'browseEndpoint': {
                                      'browseId': 'FEmusic_library_landing',
                                    },
                                  },
                                },
                              },
                              {
                                'chipCloudChipRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'Artists'},
                                    ],
                                  },
                                  'isSelected': false,
                                  'navigationEndpoint': {
                                    'browseEndpoint': {
                                      'browseId':
                                          'FEmusic_library_corpus_track_artists',
                                    },
                                  },
                                },
                              },
                              // Icon-only clear chip without browseEndpoint should be skipped.
                              {
                                'chipCloudChipRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': ''},
                                    ],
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
                                  'additionalControls': [
                                    {
                                      'musicSortFilterButtonRenderer': {
                                        'title': {
                                          'runs': [
                                            {'text': 'Recent activity'},
                                          ],
                                        },
                                        'menu': {
                                          'musicMultiSelectMenuRenderer': {
                                            'options': [
                                              {
                                                'musicMultiSelectMenuItemRenderer': {
                                                  'title': {
                                                    'runs': [
                                                      {
                                                        'text':
                                                            'Recent activity',
                                                      },
                                                    ],
                                                  },
                                                  'selectedCommand': {
                                                    'reloadContinuationData': {
                                                      'continuation':
                                                          'sort_recent_token',
                                                    },
                                                  },
                                                },
                                              },
                                              {
                                                'musicMultiSelectMenuItemRenderer': {
                                                  'title': {
                                                    'runs': [
                                                      {'text': 'A to Z'},
                                                    ],
                                                  },
                                                  'selectedCommand': {
                                                    'reloadContinuationData': {
                                                      'continuation':
                                                          'sort_az_token',
                                                    },
                                                  },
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
                              'items': [
                                {
                                  'musicTwoRowItemRenderer': {
                                    'title': {
                                      'runs': [
                                        {'text': 'Liked Music'},
                                      ],
                                    },
                                    'subtitle': {
                                      'runs': [
                                        {'text': 'Auto playlist'},
                                      ],
                                    },
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': 'VLLM',
                                        'browseEndpointContextSupportedConfigs': {
                                          'browseEndpointContextMusicConfig': {
                                            'pageType':
                                                'MUSIC_PAGE_TYPE_PLAYLIST',
                                          },
                                        },
                                      },
                                    },
                                    'thumbnailRenderer': {
                                      'musicThumbnailRenderer': {
                                        'thumbnail': {
                                          'thumbnails': [
                                            {
                                              'url': 'https://img/lm.jpg',
                                              'width': 120,
                                              'height': 120,
                                            },
                                          ],
                                        },
                                      },
                                    },
                                  },
                                },
                                {
                                  'musicTwoRowItemRenderer': {
                                    'title': {
                                      'runs': [
                                        {'text': 'Daft Punk'},
                                      ],
                                    },
                                    'subtitle': {
                                      'runs': [
                                        {'text': 'Artist'},
                                      ],
                                    },
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': 'MPLAUC_artist_123',
                                        'browseEndpointContextSupportedConfigs': {
                                          'browseEndpointContextMusicConfig': {
                                            'pageType':
                                                'MUSIC_PAGE_TYPE_LIBRARY_ARTIST',
                                          },
                                        },
                                      },
                                    },
                                    'thumbnailRenderer': {
                                      'musicThumbnailRenderer': {
                                        'thumbnail': {
                                          'thumbnails': [
                                            {
                                              'url': 'https://img/dp.jpg',
                                              'width': 120,
                                              'height': 120,
                                            },
                                          ],
                                        },
                                      },
                                    },
                                  },
                                },
                                {
                                  'musicTwoRowItemRenderer': {
                                    'title': {
                                      'runs': [
                                        {'text': 'Discovery'},
                                      ],
                                    },
                                    'subtitle': {
                                      'runs': [
                                        {
                                          'text': 'Daft Punk',
                                          'navigationEndpoint': {
                                            'browseEndpoint': {
                                              'browseId': 'UC_dp',
                                              'browseEndpointContextSupportedConfigs': {
                                                'browseEndpointContextMusicConfig': {
                                                  'pageType':
                                                      'MUSIC_PAGE_TYPE_ARTIST',
                                                },
                                              },
                                            },
                                          },
                                        },
                                      ],
                                    },
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': 'MPREb_disc',
                                        'browseEndpointContextSupportedConfigs':
                                            {
                                              'browseEndpointContextMusicConfig':
                                                  {
                                                    'pageType':
                                                        'MUSIC_PAGE_TYPE_ALBUM',
                                                  },
                                            },
                                      },
                                    },
                                    'thumbnailRenderer': {
                                      'musicThumbnailRenderer': {
                                        'thumbnail': {
                                          'thumbnails': [
                                            {
                                              'url': 'https://img/al.jpg',
                                              'width': 120,
                                              'height': 120,
                                            },
                                          ],
                                        },
                                      },
                                    },
                                  },
                                },
                                {
                                  'musicTwoRowItemRenderer': {
                                    'title': {
                                      'runs': [
                                        {'text': 'Tech Show'},
                                      ],
                                    },
                                    'subtitle': {
                                      'runs': [
                                        {'text': 'Podcast Host'},
                                      ],
                                    },
                                    'navigationEndpoint': {
                                      'browseEndpoint': {
                                        'browseId': 'MPSPPL_POD_1',
                                        'browseEndpointContextSupportedConfigs': {
                                          'browseEndpointContextMusicConfig': {
                                            'pageType':
                                                'MUSIC_PAGE_TYPE_PODCAST_SHOW_DETAIL_PAGE',
                                          },
                                        },
                                      },
                                    },
                                    'thumbnailRenderer': {
                                      'musicThumbnailRenderer': {
                                        'thumbnail': {
                                          'thumbnails': [
                                            {
                                              'url': 'https://img/pod.jpg',
                                              'width': 120,
                                              'height': 120,
                                            },
                                          ],
                                        },
                                      },
                                    },
                                  },
                                },
                              ],
                              'continuations': [
                                {
                                  'nextContinuationData': {
                                    'continuation': 'next_page_tok_1',
                                  },
                                },
                              ],
                            },
                          },
                          {
                            'musicShelfRenderer': {
                              'contents': [
                                {
                                  'musicResponsiveListItemRenderer': {
                                    'playlistItemData': {
                                      'videoId': 'dQw4w9WgXcQ',
                                    },
                                    'flexColumns': [
                                      {
                                        'musicResponsiveListItemFlexColumnRenderer': {
                                          'text': {
                                            'runs': [
                                              {
                                                'text': 'Track One',
                                                'navigationEndpoint': {
                                                  'watchEndpoint': {
                                                    'videoId': 'dQw4w9WgXcQ',
                                                    'watchEndpointMusicSupportedConfigs': {
                                                      'watchEndpointMusicConfig': {
                                                        'musicVideoType':
                                                            'MUSIC_VIDEO_TYPE_ATV',
                                                      },
                                                    },
                                                  },
                                                },
                                              },
                                            ],
                                          },
                                        },
                                      },
                                      {
                                        'musicResponsiveListItemFlexColumnRenderer': {
                                          'text': {
                                            'runs': [
                                              {
                                                'text': 'Artist One',
                                                'navigationEndpoint': {
                                                  'browseEndpoint': {
                                                    'browseId': 'UC_artist1',
                                                    'browseEndpointContextSupportedConfigs': {
                                                      'browseEndpointContextMusicConfig': {
                                                        'pageType':
                                                            'MUSIC_PAGE_TYPE_ARTIST',
                                                      },
                                                    },
                                                  },
                                                },
                                              },
                                            ],
                                          },
                                        },
                                      },
                                    ],
                                    'thumbnail': {
                                      'musicThumbnailRenderer': {
                                        'thumbnail': {
                                          'thumbnails': [
                                            {
                                              'url': 'https://img/s1.jpg',
                                              'width': 60,
                                              'height': 60,
                                            },
                                          ],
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
                },
              ],
            },
          },
        };

        final page = LibraryParser.parsePage(raw);

        expect(page.chips, hasLength(2));
        expect(page.chips[0].title, 'Playlists');
        expect(page.chips[0].isSelected, isTrue);
        // Selected chip uses onDeselectedCommand to toggle back to landing.
        expect(page.chips[0].browseId, 'FEmusic_library_landing');
        expect(page.chips[1].title, 'Artists');
        expect(page.chips[1].isSelected, isFalse);
        expect(page.chips[1].browseId, 'FEmusic_library_corpus_track_artists');

        expect(page.sortOptions, hasLength(2));
        expect(page.sortOptions[0].title, 'Recent activity');
        expect(page.sortOptions[0].isSelected, isTrue);
        expect(page.sortOptions[0].continuation, 'sort_recent_token');
        expect(page.sortOptions[1].title, 'A to Z');
        expect(page.sortOptions[1].isSelected, isFalse);
        expect(page.sortOptions[1].continuation, 'sort_az_token');

        expect(page.continuation, 'next_page_tok_1');
        expect(page.items, hasLength(5));

        final playlist = page.items[0] as PlaylistDetailed;
        expect(playlist.playlistId, 'LM');
        expect(playlist.name, 'Liked Music');

        final artist = page.items[1] as ArtistDetailed;
        expect(artist.artistId, 'UC_artist_123');
        expect(artist.name, 'Daft Punk');

        final album = page.items[2] as AlbumDetailed;
        expect(album.albumId, 'MPREb_disc');
        expect(album.name, 'Discovery');

        final podcast = page.items[3] as PodcastDetailed;
        expect(podcast.browseId, 'MPSPPL_POD_1');
        expect(podcast.name, 'Tech Show');

        final song = page.items[4] as SongDetailed;
        expect(song.videoId, 'dQw4w9WgXcQ');
        expect(song.name, 'Track One');
      },
    );
  });

  group('LibraryParser.parseAddToPlaylistTargets', () {
    test('parses targets and containsSelectedVideos flag', () {
      final raw = {
        'contents': [
          {
            'addToPlaylistRenderer': {
              'playlists': [
                {
                  'playlistAddToOptionRenderer': {
                    'playlistId': 'PL_1',
                    'title': {
                      'runs': [
                        {'text': 'Focus'},
                      ],
                    },
                    'privacy': 'PRIVATE',
                    'containsSelectedVideos': 'ALL',
                  },
                },
                {
                  'playlistAddToOptionRenderer': {
                    'playlistId': 'PL_2',
                    'title': {'simpleText': 'Workout'},
                    'privacy': 'PUBLIC',
                    'containsSelectedVideos': 'NONE',
                  },
                },
              ],
            },
          },
        ],
      };

      final targets = LibraryParser.parseAddToPlaylistTargets(raw);
      expect(targets, hasLength(2));
      expect(targets[0].playlistId, 'PL_1');
      expect(targets[0].title, 'Focus');
      expect(targets[0].privacy, 'PRIVATE');
      expect(targets[0].containsVideo, isTrue);
      expect(targets[1].playlistId, 'PL_2');
      expect(targets[1].title, 'Workout');
      expect(targets[1].containsVideo, isFalse);
    });

    test('skips non-editable system playlists and accepts SOME flag', () {
      final raw = {
        'contents': [
          {
            'addToPlaylistRenderer': {
              'playlists': [
                {
                  'playlistAddToOptionRenderer': {
                    'playlistId': 'LM',
                    'title': {'simpleText': 'Liked Music'},
                  },
                },
                {
                  'playlistAddToOptionRenderer': {
                    'playlistId': 'VLSE',
                    'title': {'simpleText': 'Episodes for Later'},
                  },
                },
                {
                  'playlistAddToOptionRenderer': {
                    'playlistId': 'WL',
                    'title': {'simpleText': 'Watch Later'},
                  },
                },
                {
                  'playlistAddToOptionRenderer': {
                    'playlistId': 'PL_OK',
                    'title': {'simpleText': 'Roadtrip'},
                    'containsSelectedVideos': 'SOME',
                  },
                },
              ],
            },
          },
        ],
      };

      final targets = LibraryParser.parseAddToPlaylistTargets(raw);
      expect(targets, hasLength(1));
      expect(targets.single.playlistId, 'PL_OK');
      expect(targets.single.containsVideo, isTrue);
    });

    test(
      'PlaylistParser.parse never marks LM as editable even with setVideoId',
      () {
        final playlist = PlaylistParser.parse(
          {'tabs': const []},
          'VLLM',
          tracks: [
            VideoDetailed(
              type: 'VIDEO',
              videoId: 'abc12345678',
              name: 'Liked Song',
              artists: const [],
              thumbnails: const [],
              setVideoId: 'SET_LM_1',
            ),
          ],
        );
        expect(playlist.isEditable, isFalse);
      },
    );
  });

  group('Existing parser auth-state extensions', () {
    test('VideoParser.parsePlaylistVideo extracts setVideoId', () {
      final row = {
        'playlistItemData': {'videoId': 'abc12345678', 'setVideoId': 'SET_999'},
        'flexColumns': [
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {'text': 'Song A'},
                ],
              },
            },
          },
          {
            'musicResponsiveListItemFlexColumnRenderer': {
              'text': {
                'runs': [
                  {'text': 'Artist A'},
                ],
              },
            },
          },
        ],
      };
      final parsed = VideoParser.parsePlaylistVideo(row);
      expect(parsed, isNotNull);
      expect(parsed!.videoId, 'abc12345678');
      expect(parsed.setVideoId, 'SET_999');
    });

    test(
      'VideoParser.parsePlaylistVideo extracts playlistSetVideoId and menu remove fallback',
      () {
        final withPlaylistSetVideoId = {
          'playlistItemData': {
            'videoId': 'abc12345678',
            'playlistSetVideoId': 'PSET_123',
          },
          'flexColumns': [
            {
              'musicResponsiveListItemFlexColumnRenderer': {
                'text': {
                  'runs': [
                    {'text': 'Song B'},
                  ],
                },
              },
            },
          ],
        };
        expect(
          VideoParser.parsePlaylistVideo(withPlaylistSetVideoId)?.setVideoId,
          'PSET_123',
        );

        final withMenuRemoveEndpoint = {
          'playlistItemData': {'videoId': 'abc12345678'},
          'flexColumns': [
            {
              'musicResponsiveListItemFlexColumnRenderer': {
                'text': {
                  'runs': [
                    {'text': 'Song C'},
                  ],
                },
              },
            },
          ],
          'menu': {
            'menuRenderer': {
              'items': [
                {
                  'menuServiceItemRenderer': {
                    'serviceEndpoint': {
                      'playlistEditEndpoint': {
                        'playlistId': 'PL_1',
                        'actions': [
                          {
                            'action': 'ACTION_REMOVE_VIDEO',
                            'setVideoId': 'MENU_SET_456',
                            'removedVideoId': 'abc12345678',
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
        expect(
          VideoParser.parsePlaylistVideo(withMenuRemoveEndpoint)?.setVideoId,
          'MENU_SET_456',
        );
      },
    );

    test('ArtistParser.parse extracts isSubscribed', () {
      final raw = {
        'header': {
          'musicImmersiveHeaderRenderer': {
            'title': {
              'runs': [
                {'text': 'Artist X'},
              ],
            },
            'subscriptionButton': {
              'subscribeButtonRenderer': {
                'channelId': 'UC_X',
                'subscribed': true,
              },
            },
          },
        },
      };
      final artist = ArtistParser.parse(raw, 'UC_X');
      expect(artist.isSubscribed, isTrue);
      expect(artist.channelId, 'UC_X');
    });

    test('AlbumParser.parse extracts isSaved from header toggle', () {
      final raw = {
        'contents': {
          'twoColumnBrowseResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicResponsiveHeaderRenderer': {
                            'title': {
                              'runs': [
                                {'text': 'Album X'},
                              ],
                            },
                            'straplineTextOne': {
                              'runs': [
                                {'text': 'Artist X'},
                              ],
                            },
                            'subtitle': {
                              'runs': [
                                {'text': '2024'},
                              ],
                            },
                            'buttons': [
                              {
                                'toggleButtonRenderer': {
                                  'isToggled': true,
                                  'defaultIcon': {'iconType': 'LIBRARY_ADD'},
                                },
                              },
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
      };
      final album = AlbumParser.parse(raw, 'MPREb_X');
      expect(album.isSaved, isTrue);
    });

    test('PlaylistParser.parse extracts isSaved and isEditable', () {
      final raw = {
        'contents': {
          'twoColumnBrowseResultsRenderer': {
            'tabs': [
              {
                'tabRenderer': {
                  'content': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicEditablePlaylistDetailHeaderRenderer': {
                            'header': {
                              'musicResponsiveHeaderRenderer': {
                                'title': {
                                  'runs': [
                                    {'text': 'My Playlist'},
                                  ],
                                },
                                'secondSubtitle': {
                                  'runs': [
                                    {'text': '1 track'},
                                  ],
                                },
                                'buttons': [
                                  {
                                    'toggleButtonRenderer': {
                                      'isToggled': false,
                                      'defaultIcon': {
                                        'iconType': 'BOOKMARK_BORDER',
                                      },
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
                },
              },
            ],
          },
        },
      };
      final playlist = PlaylistParser.parse(raw, 'VLPL_OWNED');
      expect(playlist.isEditable, isTrue);
      expect(playlist.isSaved, isFalse);
    });

    test(
      'PlaylistParser.parse keeps saved third-party playlist non-editable even when tracks carry playlistSetVideoId',
      () {
        final raw = {
          'contents': {
            'twoColumnBrowseResultsRenderer': {
              'tabs': [
                {
                  'tabRenderer': {
                    'content': {
                      'sectionListRenderer': {
                        'contents': [
                          {
                            'musicResponsiveHeaderRenderer': {
                              'title': {
                                'runs': [
                                  {'text': 'Someone Else Playlist'},
                                ],
                              },
                              'secondSubtitle': {
                                'runs': [
                                  {'text': '1 track'},
                                ],
                              },
                              'buttons': [
                                {
                                  'toggleButtonRenderer': {
                                    'isToggled': true,
                                    'defaultIcon': {
                                      'iconType': 'BOOKMARK_BORDER',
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
                },
              ],
              'secondaryContents': {
                'sectionListRenderer': {
                  'contents': [
                    {
                      'musicPlaylistShelfRenderer': {
                        'contents': [
                          {
                            'musicResponsiveListItemRenderer': {
                              'playlistItemData': {
                                'videoId': 'vid11111111',
                                'playlistSetVideoId': 'SET_FROM_PUBLIC_PL',
                              },
                              'flexColumns': [
                                {
                                  'musicResponsiveListItemFlexColumnRenderer': {
                                    'text': {
                                      'runs': [
                                        {'text': 'Public Track'},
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
            },
          },
        };

        final tracks = PlaylistParser.parseTracks(raw);
        expect(tracks.single.setVideoId, 'SET_FROM_PUBLIC_PL');

        final playlist = PlaylistParser.parse(
          raw,
          'VLPL_PUBLIC',
          tracks: tracks,
        );
        expect(playlist.isEditable, isFalse);
        expect(playlist.isSaved, isTrue);
      },
    );

    test(
      'PlaylistParser.parse marks playlist editable when tracks expose ACTION_REMOVE_VIDEO',
      () {
        final raw = {
          'contents': {
            'twoColumnBrowseResultsRenderer': {
              'tabs': [
                {
                  'tabRenderer': {
                    'content': {
                      'sectionListRenderer': {
                        'contents': [
                          {
                            'musicResponsiveHeaderRenderer': {
                              'title': {
                                'runs': [
                                  {'text': 'Collaborative Playlist'},
                                ],
                              },
                            },
                          },
                        ],
                      },
                    },
                  },
                },
              ],
              'secondaryContents': {
                'sectionListRenderer': {
                  'contents': [
                    {
                      'musicPlaylistShelfRenderer': {
                        'contents': [
                          {
                            'musicResponsiveListItemRenderer': {
                              'playlistItemData': {
                                'videoId': 'vid22222222',
                                'playlistSetVideoId': 'SET_COLLAB',
                              },
                              'menu': {
                                'menuRenderer': {
                                  'items': [
                                    {
                                      'menuServiceItemRenderer': {
                                        'serviceEndpoint': {
                                          'playlistEditEndpoint': {
                                            'actions': [
                                              {
                                                'action': 'ACTION_REMOVE_VIDEO',
                                                'setVideoId': 'SET_COLLAB',
                                              },
                                            ],
                                          },
                                        },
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
                  ],
                },
              },
            },
          },
        };

        final playlist = PlaylistParser.parse(raw, 'VLPL_COLLAB');
        expect(playlist.isEditable, isTrue);
      },
    );

    test('FEmusic_history extracts feedbackToken strictly from REMOVE_FROM_HISTORY', () {
      final raw = {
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
                            'contents': [
                              {
                                'musicResponsiveListItemRenderer': {
                                  'playlistItemData': {
                                    'videoId': 'hist1111111',
                                  },
                                  'flexColumns': [
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer': {
                                        'text': {
                                          'runs': [
                                            {
                                              'text': 'History Song',
                                              'navigationEndpoint': {
                                                'watchEndpoint': {
                                                  'videoId': 'hist1111111',
                                                  'watchEndpointMusicSupportedConfigs': {
                                                    'watchEndpointMusicConfig': {
                                                      'musicVideoType':
                                                          'MUSIC_VIDEO_TYPE_ATV',
                                                    },
                                                  },
                                                },
                                              },
                                            },
                                          ],
                                        },
                                      },
                                    },
                                  ],
                                  'menu': {
                                    'menuRenderer': {
                                      'items': [
                                        {
                                          'menuServiceItemRenderer': {
                                            'icon': {
                                              'iconType': 'NOT_INTERESTED',
                                            },
                                            'serviceEndpoint': {
                                              'feedbackEndpoint': {
                                                'feedbackToken': 'wrong_token',
                                              },
                                            },
                                          },
                                        },
                                        {
                                          'menuServiceItemRenderer': {
                                            'icon': {
                                              'iconType': 'REMOVE_FROM_HISTORY',
                                            },
                                            'serviceEndpoint': {
                                              'feedbackEndpoint': {
                                                'feedbackToken':
                                                    'remove_tok_123',
                                              },
                                            },
                                          },
                                        },
                                      ],
                                    },
                                  },
                                },
                              },
                              {
                                'musicResponsiveListItemRenderer': {
                                  'playlistItemData': {
                                    'videoId': 'hist2222222',
                                  },
                                  'flexColumns': [
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer':
                                          {
                                            'text': {
                                              'runs': [
                                                {'text': 'No Remove Token'},
                                              ],
                                            },
                                          },
                                    },
                                  ],
                                  'menu': {
                                    'menuRenderer': {
                                      'items': [
                                        {
                                          'menuServiceItemRenderer': {
                                            'icon': {'iconType': 'DISMISS'},
                                            'serviceEndpoint': {
                                              'feedbackEndpoint': {
                                                'feedbackToken': 'dismiss_only',
                                              },
                                            },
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
                      ],
                    },
                  },
                },
              },
            ],
          },
        },
      };

      final page = LibraryParser.parsePage(raw);
      expect(page.items, hasLength(2));
      final first = page.items[0] as SongDetailed;
      final second = page.items[1] as SongDetailed;
      expect(first.feedbackToken, 'remove_tok_123');
      expect(second.feedbackToken, isNull);
    });
  });
}
