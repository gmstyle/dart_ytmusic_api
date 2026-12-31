import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

class _CapturedRequest {
  final String path;
  final Map<String, String> headers;
  final Map<String, dynamic> body;

  _CapturedRequest(this.path, this.headers, this.body);
}

Future<({YTMusic yt, List<_CapturedRequest> requests})> _createAuthenticatedYt({
  Map<String, dynamic> Function(String path, Map<String, dynamic> body)?
  responder,
  Map<String, dynamic> Function(Uri uri, Map<String, dynamic> body)?
  uriResponder,
}) async {
  final requests = <_CapturedRequest>[];
  final mock = MockClient((req) async {
    final body = req.body.isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(req.body) as Map);
    requests.add(_CapturedRequest(req.url.path, req.headers, body));
    final payload =
        uriResponder?.call(req.url, body) ??
        responder?.call(req.url.path, body) ??
        {'status': 'STATUS_SUCCEEDED'};
    return http.Response(jsonEncode(payload), 200);
  });

  final jar = CookieJar();
  await applyAuthCookies(jar, [
    Cookie('SAPISID', 'test_sapisid')..domain = '.youtube.com',
    Cookie('LOGIN_INFO', 'test_login')..domain = '.youtube.com',
  ]);

  final yt = YTMusic.withClient(httpClient: mock, cookieJar: jar);
  const html = '''
<html><head><script>
ytcfg.set({"INNERTUBE_API_KEY":"AIzaTest","INNERTUBE_CLIENT_VERSION":"1.20260707.12.00","VISITOR_DATA":"CgtTest","USER_SESSION_ID":"9876","SESSION_INDEX":"0","DATASYNC_ID":"11223344||556677","LOGGED_IN":true,"GL":"IT","HL":"it"});
</script></head><body></body></html>
''';
  await yt.initialize(ytMusicHomeRawHtml: html);
  return (yt: yt, requests: requests);
}

void main() {
  group('YTMusic authenticated library requests & mutations', () {
    test('sends SAPISIDHASH Authorization and onBehalfOfUser', () async {
      final ctx = await _createAuthenticatedYt();
      await ctx.yt.rateSong('dQw4w9WgXcQ', LikeStatus.like);

      expect(ctx.requests, hasLength(1));
      final req = ctx.requests.single;
      expect(req.path, '/youtubei/v1/like/like');
      expect(req.headers['Authorization'], startsWith('SAPISIDHASH '));
      expect(req.headers['X-Youtube-Bootstrap-Logged-In'], 'true');
      expect(req.body['context']['user']['onBehalfOfUser'], '11223344');
      expect(req.body['target'], {'videoId': 'dQw4w9WgXcQ'});
    });

    test(
      'rateSong validates videoId and routes all LikeStatus endpoints',
      () async {
        final ctx = await _createAuthenticatedYt();

        await expectLater(
          () => ctx.yt.rateSong('bad', LikeStatus.like),
          throwsArgumentError,
        );

        await ctx.yt.rateSong('dQw4w9WgXcQ', LikeStatus.dislike);
        await ctx.yt.rateSong('dQw4w9WgXcQ', LikeStatus.indifferent);

        expect(ctx.requests.map((r) => r.path), [
          '/youtubei/v1/like/dislike',
          '/youtubei/v1/like/removelike',
        ]);
      },
    );

    test('ratePlaylist strips VL and MPSP prefixes', () async {
      final ctx = await _createAuthenticatedYt();

      await ctx.yt.ratePlaylist('VLPL_123', LikeStatus.like);
      await ctx.yt.ratePlaylist('MPSPPL_456', LikeStatus.indifferent);

      expect(ctx.requests[0].path, '/youtubei/v1/like/like');
      expect(ctx.requests[0].body['target'], {'playlistId': 'PL_123'});
      expect(ctx.requests[1].path, '/youtubei/v1/like/removelike');
      expect(ctx.requests[1].body['target'], {'playlistId': 'PL_456'});
    });

    test(
      'setArtistSubscription strips MPLA and omits params on unsubscribe',
      () async {
        final ctx = await _createAuthenticatedYt();

        await ctx.yt.setArtistSubscription('MPLAUC_artist_1', subscribed: true);
        await ctx.yt.setArtistSubscription('UC_artist_1', subscribed: false);

        expect(ctx.requests[0].path, '/youtubei/v1/subscription/subscribe');
        expect(ctx.requests[0].body['channelIds'], ['UC_artist_1']);
        expect(ctx.requests[0].body['params'], 'EgIIAhgA');

        expect(ctx.requests[1].path, '/youtubei/v1/subscription/unsubscribe');
        expect(ctx.requests[1].body['channelIds'], ['UC_artist_1']);
        expect(ctx.requests[1].body.containsKey('params'), isFalse);
      },
    );

    test('playlist lifecycle: create, add, remove, rename, delete', () async {
      final ctx = await _createAuthenticatedYt(
        responder: (path, body) {
          if (path.endsWith('playlist/create')) {
            return {'status': 'STATUS_SUCCEEDED', 'playlistId': 'PL_CREATED'};
          }
          return {'status': 'STATUS_SUCCEEDED'};
        },
      );

      final createdId = await ctx.yt.createPlaylist(
        'My Mix',
        privacy: PlaylistPrivacy.unlisted,
        videoIds: const ['dQw4w9WgXcQ'],
      );
      expect(createdId, 'PL_CREATED');
      expect(ctx.requests[0].path, '/youtubei/v1/playlist/create');
      expect(ctx.requests[0].body['privacyStatus'], 'UNLISTED');
      expect(ctx.requests[0].body['videoIds'], ['dQw4w9WgXcQ']);

      await ctx.yt.addVideosToPlaylist('VLPL_CREATED', const ['abc12345678']);
      expect(ctx.requests[1].path, '/youtubei/v1/browse/edit_playlist');
      expect(ctx.requests[1].body['playlistId'], 'PL_CREATED');
      expect(ctx.requests[1].body['actions'], [
        {'action': 'ACTION_ADD_VIDEO', 'addedVideoId': 'abc12345678'},
      ]);

      await ctx.yt.removeVideoFromPlaylist(
        'VLPL_CREATED',
        setVideoId: 'SET_1',
        videoId: 'abc12345678',
      );
      expect(ctx.requests[2].body['actions'], [
        {
          'action': 'ACTION_REMOVE_VIDEO',
          'setVideoId': 'SET_1',
          'removedVideoId': 'abc12345678',
        },
      ]);

      await ctx.yt.renamePlaylist('VLPL_CREATED', 'Renamed Mix');
      expect(ctx.requests[3].body['actions'], [
        {'action': 'ACTION_SET_PLAYLIST_NAME', 'playlistName': 'Renamed Mix'},
      ]);

      await ctx.yt.deletePlaylist('VLPL_CREATED');
      expect(ctx.requests[4].path, '/youtubei/v1/playlist/delete');
      expect(ctx.requests[4].body['playlistId'], 'PL_CREATED');
    });

    test('throws when mutation returns non-succeeded status', () async {
      final ctx = await _createAuthenticatedYt(
        responder: (_, _) => {
          'status': 'STATUS_FAILED',
          'actions': [
            {
              'notificationActionRenderer': {
                'responseText': {'simpleText': 'Playlist not found'},
              },
            },
          ],
        },
      );

      await expectLater(
        () => ctx.yt.renamePlaylist('PL_1', 'Test'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Playlist not found'),
          ),
        ),
      );
    });

    test(
      'addVideosToPlaylist treats duplicate-confirm STATUS_FAILED as idempotent when allowDuplicates is false',
      () async {
        final ctx = await _createAuthenticatedYt(
          responder: (_, _) => {
            'status': 'STATUS_FAILED',
            'actions': [
              {
                'openPopupAction': {
                  'popup': {
                    'confirmDialogRenderer': {
                      'title': {'simpleText': 'Already in playlist'},
                      'confirmButton': {
                        'buttonRenderer': {
                          'serviceEndpoint': {
                            'playlistEditEndpoint': {
                              'playlistId': 'PL_1',
                              'actions': [
                                {
                                  'action': 'ACTION_ADD_VIDEO',
                                  'addedVideoId': 'abc12345678',
                                  'dedupeOption': 'DEDUPE_OPTION_SKIP',
                                },
                              ],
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
        );

        await ctx.yt.addVideosToPlaylist('PL_1', const ['abc12345678']);
        expect(ctx.requests, hasLength(1));

        // Partial duplicate in a multi-video batch must still fail.
        await expectLater(
          () => ctx.yt.addVideosToPlaylist('PL_1', const [
            'abc12345678',
            'xyz98765432',
          ]),
          throwsException,
        );
      },
    );

    test(
      'addVideosToPlaylist sends DEDUPE_OPTION_SKIP when allowDuplicates is true',
      () async {
        final ctx = await _createAuthenticatedYt();

        await ctx.yt.addVideosToPlaylist('PL_1', const [
          'abc12345678',
        ], allowDuplicates: true);
        expect(ctx.requests.single.body['actions'], [
          {
            'action': 'ACTION_ADD_VIDEO',
            'addedVideoId': 'abc12345678',
            'dedupeOption': 'DEDUPE_OPTION_SKIP',
          },
        ]);
      },
    );

    test('getLibraryPage sends browseId and continuation properly', () async {
      final ctx = await _createAuthenticatedYt(
        responder: (_, _) => {'contents': {}},
      );

      await ctx.yt.getLibraryPage();
      await ctx.yt.getLibraryPage(continuation: 'cont_tok');

      expect(ctx.requests[0].path, '/youtubei/v1/browse');
      expect(ctx.requests[0].body['browseId'], feMusicLibraryLanding);
      expect(ctx.requests[1].body['continuation'], 'cont_tok');
    });

    test(
      'getPlaylist ignores outer sectionListRenderer suggestion continuations when playlist shelf has no continuation',
      () async {
        final ctx = await _createAuthenticatedYt(
          uriResponder: (uri, _) {
            if (uri.queryParameters['continuation'] == 'suggestions_tok') {
              return {
                'continuationContents': {
                  'sectionListContinuation': {
                    'contents': [
                      {
                        'musicShelfRenderer': {
                          'contents': [
                            {
                              'musicResponsiveListItemRenderer': {
                                'playlistItemData': {'videoId': 'sug11111111'},
                                'flexColumns': [
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Suggested Song'},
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
              };
            }

            return {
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
                                          {'text': 'Empty Owned Playlist'},
                                        ],
                                      },
                                      'secondSubtitle': {
                                        'runs': [
                                          {'text': '0 tracks'},
                                        ],
                                      },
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
                  'secondaryContents': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicPlaylistShelfRenderer': {
                            'playlistId': 'PL_EMPTY',
                            'contents': [],
                          },
                        },
                      ],
                      'continuations': [
                        {
                          'nextContinuationData': {
                            'continuation': 'suggestions_tok',
                          },
                        },
                      ],
                    },
                  },
                },
              },
            };
          },
        );

        final playlist = await ctx.yt.getPlaylist('PL_EMPTY');
        expect(playlist.name, 'Empty Owned Playlist');
        expect(playlist.isEditable, isTrue);
        expect(playlist.videoCount, 0);
        expect(playlist.tracks, isEmpty);
        expect(playlist.suggestionsContinuation, 'suggestions_tok');
        expect(ctx.requests, hasLength(1));
      },
    );

    test(
      'getPlaylist paginates musicPlaylistShelfRenderer continuationItemRenderer without mixing suggestions',
      () async {
        final ctx = await _createAuthenticatedYt(
          uriResponder: (uri, _) {
            final cont = uri.queryParameters['continuation'];
            if (cont == 'shelf_page_2') {
              return {
                'onResponseReceivedActions': [
                  {
                    'appendContinuationItemsAction': {
                      'continuationItems': [
                        {
                          'musicResponsiveListItemRenderer': {
                            'playlistItemData': {
                              'videoId': 'trk22222222',
                              'setVideoId': 'SET_2',
                            },
                            'flexColumns': [
                              {
                                'musicResponsiveListItemFlexColumnRenderer': {
                                  'text': {
                                    'runs': [
                                      {'text': 'Track Two'},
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
              };
            }

            return {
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
                                          {'text': 'My 2-Track Playlist'},
                                        ],
                                      },
                                      'secondSubtitle': {
                                        'runs': [
                                          {'text': '2 tracks'},
                                        ],
                                      },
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
                  'secondaryContents': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicPlaylistShelfRenderer': {
                            'playlistId': 'PL_TWO',
                            'contents': [
                              {
                                'musicResponsiveListItemRenderer': {
                                  'playlistItemData': {
                                    'videoId': 'trk11111111',
                                    'setVideoId': 'SET_1',
                                  },
                                  'flexColumns': [
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer':
                                          {
                                            'text': {
                                              'runs': [
                                                {'text': 'Track One'},
                                              ],
                                            },
                                          },
                                    },
                                  ],
                                },
                              },
                              {
                                'continuationItemRenderer': {
                                  'continuationEndpoint': {
                                    'continuationCommand': {
                                      'token': 'shelf_page_2',
                                    },
                                  },
                                },
                              },
                            ],
                          },
                        },
                      ],
                      'continuations': [
                        {
                          'nextContinuationData': {
                            'continuation': 'suggestions_tok',
                          },
                        },
                      ],
                    },
                  },
                },
              },
            };
          },
        );

        final playlist = await ctx.yt.getPlaylist('PL_TWO');
        expect(playlist.name, 'My 2-Track Playlist');
        expect(playlist.videoCount, 2);
        expect(playlist.tracks.map((t) => t.videoId).toList(), [
          'trk11111111',
          'trk22222222',
        ]);
        expect(playlist.tracks.map((t) => t.setVideoId).toList(), [
          'SET_1',
          'SET_2',
        ]);
      },
    );

    test('getSong extracts SongFull.likeStatus from /next', () async {
      final ctx = await _createAuthenticatedYt(
        responder: (path, body) {
          if (path.endsWith('player')) {
            return {
              'videoDetails': {
                'videoId': 'dQw4w9WgXcQ',
                'title': 'Song',
                'lengthSeconds': '180',
                'author': 'Artist',
                'channelId': 'UC_1',
                'thumbnails': const [],
              },
              'streamingData': {
                'formats': const [],
                'adaptiveFormats': const [],
              },
            };
          }
          if (path.endsWith('next')) {
            return {
              'playerOverlays': {
                'playerOverlayRenderer': {
                  'actions': [
                    {
                      'likeButtonRenderer': {
                        'target': {'videoId': 'dQw4w9WgXcQ'},
                        'likeStatus': 'LIKE',
                      },
                    },
                  ],
                },
              },
              'contents': {
                'singleColumnMusicWatchNextResultsRenderer': {
                  'tabbedRenderer': {
                    'watchNextTabbedResultsRenderer': {
                      'tabs': [
                        {
                          'tabRenderer': {
                            'content': {
                              'musicQueueRenderer': {
                                'content': {
                                  'playlistPanelRenderer': {
                                    'contents': [
                                      {
                                        'playlistPanelVideoRenderer': {
                                          'title': {
                                            'runs': [
                                              {'text': 'Song'},
                                            ],
                                          },
                                        },
                                      },
                                    ],
                                  },
                                },
                              },
                            },
                          },
                        },
                      ],
                    },
                  },
                },
              },
            };
          }
          return {'status': 'STATUS_SUCCEEDED'};
        },
      );

      final song = await ctx.yt.getSong('dQw4w9WgXcQ');
      expect(song.likeStatus, LikeStatus.like);
    });

    test(
      'getPlaylistSuggestions parses sectionListContinuation, reloadContinuationData, and musicShelfContinuation',
      () async {
        final ctx = await _createAuthenticatedYt(
          uriResponder: (uri, _) {
            final cont = uri.queryParameters['continuation'];
            if (cont == 'suggestions_tok') {
              return {
                'continuationContents': {
                  'sectionListContinuation': {
                    'contents': [
                      {
                        'musicShelfRenderer': {
                          'contents': [
                            {
                              'musicResponsiveListItemRenderer': {
                                'playlistItemData': {'videoId': 'sug11111111'},
                                'flexColumns': [
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Suggested One'},
                                            ],
                                          },
                                        },
                                  },
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Artist A'},
                                              {'text': ' - '},
                                              {'text': '3:21'},
                                            ],
                                          },
                                        },
                                  },
                                ],
                              },
                            },
                            {
                              'musicResponsiveListItemRenderer': {
                                'playlistItemData': {'videoId': 'sug11111111'},
                                'flexColumns': [
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Duplicate Suggested'},
                                            ],
                                          },
                                        },
                                  },
                                ],
                              },
                            },
                          ],
                          'continuations': [
                            {
                              'reloadContinuationData': {
                                'continuation': 'refresh_tok_1',
                              },
                            },
                          ],
                        },
                      },
                    ],
                  },
                },
              };
            }
            if (cont == 'refresh_tok_1') {
              return {
                'continuationContents': {
                  'musicShelfContinuation': {
                    'contents': [
                      {
                        'musicResponsiveListItemRenderer': {
                          'playlistItemData': {'videoId': 'sug22222222'},
                          'flexColumns': [
                            {
                              'musicResponsiveListItemFlexColumnRenderer': {
                                'text': {
                                  'runs': [
                                    {'text': 'Suggested Two'},
                                  ],
                                },
                              },
                            },
                          ],
                        },
                      },
                    ],
                    'continuations': [
                      {
                        'reloadContinuationData': {
                          'continuation': 'refresh_tok_2',
                        },
                      },
                    ],
                  },
                },
              };
            }
            if (cont == 'refresh_tok_2') {
              return {
                'onResponseReceivedActions': [
                  {
                    'reloadContinuationItemsCommand': {
                      'continuationItems': [
                        {
                          'musicShelfRenderer': {
                            'contents': [
                              {
                                'musicResponsiveListItemRenderer': {
                                  'playlistItemData': {
                                    'videoId': 'sug33333333',
                                  },
                                  'flexColumns': [
                                    {
                                      'musicResponsiveListItemFlexColumnRenderer':
                                          {
                                            'text': {
                                              'runs': [
                                                {'text': 'Suggested Three'},
                                              ],
                                            },
                                          },
                                    },
                                  ],
                                },
                              },
                            ],
                            'bottomButton': {
                              'buttonRenderer': {
                                'command': {
                                  'continuationCommand': {
                                    'token': 'refresh_tok_3',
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
              };
            }
            return {
              'contents': {
                'twoColumnBrowseResultsRenderer': {
                  'secondaryContents': {
                    'sectionListRenderer': {
                      'contents': [
                        {
                          'musicPlaylistShelfRenderer': {
                            'playlistId': 'PL_EMPTY',
                            'contents': [],
                          },
                        },
                      ],
                      'continuations': [
                        {
                          'nextContinuationData': {
                            'continuation': 'suggestions_tok',
                          },
                        },
                      ],
                    },
                  },
                },
              },
            };
          },
        );

        // Without continuation: fetches browse first, then follows suggestions_tok.
        final first = await ctx.yt.getPlaylistSuggestions('PL_EMPTY');
        expect(first.tracks.map((t) => t.videoId), ['sug11111111']);
        expect(first.tracks.first.duration, 201);
        expect(first.continuation, 'refresh_tok_1');
        expect(ctx.requests, hasLength(2));

        // Refresh using reloadContinuationData -> musicShelfContinuation.
        final second = await ctx.yt.getPlaylistSuggestions(
          'PL_EMPTY',
          continuation: first.continuation,
        );
        expect(second.tracks.map((t) => t.videoId), ['sug22222222']);
        expect(second.continuation, 'refresh_tok_2');
        expect(ctx.requests, hasLength(3));

        // Refresh using reloadContinuationItemsCommand + bottomButton token.
        final third = await ctx.yt.getPlaylistSuggestions(
          'PL_EMPTY',
          continuation: second.continuation,
        );
        expect(third.tracks.map((t) => t.videoId), ['sug33333333']);
        expect(third.continuation, 'refresh_tok_3');
      },
    );

    test(
      'getPlaylistSuggestions returns empty when browse has no suggestions continuation',
      () async {
        final ctx = await _createAuthenticatedYt(
          uriResponder: (_, _) => {
            'contents': {
              'twoColumnBrowseResultsRenderer': {
                'secondaryContents': {
                  'sectionListRenderer': {
                    'contents': [
                      {
                        'musicPlaylistShelfRenderer': {
                          'playlistId': 'PL_NONE',
                          'contents': [],
                        },
                      },
                    ],
                  },
                },
              },
            },
          },
        );

        final res = await ctx.yt.getPlaylistSuggestions('PL_NONE');
        expect(res.tracks, isEmpty);
        expect(res.continuation, isNull);
        expect(ctx.requests, hasLength(1));
      },
    );

    test(
      'PlaylistParser.parseSuggestionsPage unwraps musicShelfRenderer inside itemSectionRenderer',
      () {
        final parsed = PlaylistParser.parseSuggestionsPage({
          'continuationContents': {
            'sectionListContinuation': {
              'contents': [
                {
                  'itemSectionRenderer': {
                    'contents': [
                      {
                        'musicShelfRenderer': {
                          'contents': [
                            {
                              'musicResponsiveListItemRenderer': {
                                'playlistItemData': {'videoId': 'sug99999999'},
                                'flexColumns': [
                                  {
                                    'musicResponsiveListItemFlexColumnRenderer':
                                        {
                                          'text': {
                                            'runs': [
                                              {'text': 'Nested Suggestion'},
                                            ],
                                          },
                                        },
                                  },
                                ],
                              },
                            },
                          ],
                          'continuations': [
                            {
                              'reloadContinuationData': {
                                'continuation': 'nested_reload',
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
        });

        expect(parsed.tracks.map((t) => t.videoId), ['sug99999999']);
        expect(parsed.continuation, 'nested_reload');
      },
    );

    test(
      'editPlaylist batches title, description, privacy and clears description',
      () async {
        final ctx = await _createAuthenticatedYt();

        await ctx.yt.editPlaylist(
          'VLPL_EDIT',
          title: '  Updated Title  ',
          description: 'New description',
          privacy: PlaylistPrivacy.unlisted,
        );
        expect(ctx.requests, hasLength(1));
        expect(ctx.requests[0].path, '/youtubei/v1/browse/edit_playlist');
        expect(ctx.requests[0].body['playlistId'], 'PL_EDIT');
        expect(ctx.requests[0].body['actions'], [
          {
            'action': 'ACTION_SET_PLAYLIST_NAME',
            'playlistName': 'Updated Title',
          },
          {
            'action': 'ACTION_SET_PLAYLIST_DESCRIPTION',
            'playlistDescription': 'New description',
          },
          {
            'action': 'ACTION_SET_PLAYLIST_PRIVACY',
            'playlistPrivacy': 'UNLISTED',
          },
        ]);

        await ctx.yt.editPlaylist('PL_EDIT', description: '');
        expect(ctx.requests[1].body['actions'], [
          {
            'action': 'ACTION_SET_PLAYLIST_DESCRIPTION',
            'playlistDescription': '',
          },
        ]);

        await expectLater(() => ctx.yt.editPlaylist(''), throwsArgumentError);
        await expectLater(
          () => ctx.yt.editPlaylist('PL_EDIT', title: '   '),
          throwsArgumentError,
        );
        await expectLater(
          () => ctx.yt.editPlaylist('PL_EDIT'),
          throwsArgumentError,
        );
      },
    );

    test(
      'editPlaylist throws when mutation returns non-succeeded status',
      () async {
        final ctx = await _createAuthenticatedYt(
          responder: (_, _) => {'status': 'STATUS_FAILED'},
        );
        await expectLater(
          () =>
              ctx.yt.editPlaylist('PL_EDIT', privacy: PlaylistPrivacy.private),
          throwsException,
        );
      },
    );

    test(
      'movePlaylistVideo moves before successor, to end, and no-ops on self',
      () async {
        final ctx = await _createAuthenticatedYt();

        await ctx.yt.movePlaylistVideo(
          'VLPL_MOVE',
          setVideoId: 'SET_B',
          beforeSetVideoId: 'SET_A',
        );
        expect(ctx.requests[0].path, '/youtubei/v1/browse/edit_playlist');
        expect(ctx.requests[0].body['playlistId'], 'PL_MOVE');
        expect(ctx.requests[0].body['actions'], [
          {
            'action': 'ACTION_MOVE_VIDEO_BEFORE',
            'setVideoId': 'SET_B',
            'movedSetVideoIdSuccessor': 'SET_A',
          },
        ]);

        await ctx.yt.movePlaylistVideo('PL_MOVE', setVideoId: 'SET_A');
        expect(ctx.requests[1].body['actions'], [
          {'action': 'ACTION_MOVE_VIDEO_BEFORE', 'setVideoId': 'SET_A'},
        ]);

        // Self-move is a no-op.
        await ctx.yt.movePlaylistVideo(
          'PL_MOVE',
          setVideoId: 'SET_A',
          beforeSetVideoId: 'SET_A',
        );
        expect(ctx.requests, hasLength(2));

        await expectLater(
          () => ctx.yt.movePlaylistVideo('', setVideoId: 'SET_A'),
          throwsArgumentError,
        );
        await expectLater(
          () => ctx.yt.movePlaylistVideo('PL_MOVE', setVideoId: '  '),
          throwsArgumentError,
        );
      },
    );

    test(
      'removeHistoryItem posts feedback token and checks isProcessed',
      () async {
        final ctx = await _createAuthenticatedYt(
          responder: (path, body) {
            if (path.endsWith('/feedback')) {
              return {
                'feedbackResponses': [
                  {'isProcessed': true},
                ],
              };
            }
            return {'status': 'STATUS_SUCCEEDED'};
          },
        );

        await ctx.yt.removeHistoryItem('  tok_hist_1  ');
        expect(ctx.requests, hasLength(1));
        expect(ctx.requests[0].path, '/youtubei/v1/feedback');
        expect(ctx.requests[0].body['feedbackTokens'], ['tok_hist_1']);

        await expectLater(
          () => ctx.yt.removeHistoryItem('  '),
          throwsArgumentError,
        );

        final unprocessed = await _createAuthenticatedYt(
          responder: (_, _) => {
            'feedbackResponses': [
              {'isProcessed': false},
            ],
          },
        );
        await expectLater(
          () => unprocessed.yt.removeHistoryItem('tok_hist_2'),
          throwsException,
        );

        final missing = await _createAuthenticatedYt(
          responder: (_, _) => <String, dynamic>{},
        );
        await expectLater(
          () => missing.yt.removeHistoryItem('tok_hist_3'),
          throwsException,
        );
      },
    );

    test(
      'PlaylistParser.parse extracts privacy and fallback description from editHeader',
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
                            'musicEditablePlaylistDetailHeaderRenderer': {
                              'header': {
                                'musicResponsiveHeaderRenderer': {
                                  'title': {
                                    'runs': [
                                      {'text': 'My Edited Playlist'},
                                    ],
                                  },
                                  'secondSubtitle': {
                                    'runs': [
                                      {'text': '3 tracks'},
                                    ],
                                  },
                                },
                              },
                              'editHeader': {
                                'musicPlaylistEditHeaderRenderer': {
                                  'privacy': 'UNLISTED',
                                  'description': {
                                    'runs': [
                                      {'text': 'Header '},
                                      {'text': 'description'},
                                    ],
                                  },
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

        final playlist = PlaylistParser.parse(raw, 'VLPL_EDIT_META');
        expect(playlist.privacy, PlaylistPrivacy.unlisted);
        expect(playlist.description, 'Header description');
        expect(playlist.isEditable, isTrue);

        final noPrivacy = PlaylistParser.parse({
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
                                  {'text': 'Public Playlist'},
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
            },
          },
        }, 'VLPL_NO_PRIV');
        expect(noPrivacy.privacy, isNull);
      },
    );
  });
}
