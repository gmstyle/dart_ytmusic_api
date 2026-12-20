import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  group('CreditsParser.parse', () {
    test('parses track_credits_with_sections fixture', () {
      final raw = jsonDecode(
        File(
          'test/fixtures/track_credits_with_sections.json',
        ).readAsStringSync(),
      );
      final credits = CreditsParser.parse(raw, 'fRyhqobl0sk');

      expect(credits, isNotNull);
      expect(credits!.videoId, equals('fRyhqobl0sk'));
      expect(credits.title, equals('All I Want for Christmas Is You'));
      expect(credits.dialogTitle, equals('Song credits'));
      expect(credits.artists, hasLength(1));
      expect(credits.artists.first.name, equals('Mariah Carey'));
      expect(
        credits.artists.first.artistId,
        equals('UCKRnq8aBOCanYlffje7HyvA'),
      );
      expect(credits.thumbnails, hasLength(4));
      expect(credits.year, equals(1994));
      expect(credits.musicVideoType, equals('MUSIC_VIDEO_TYPE_ATV'));
      expect(credits.description, equals('Lyrics not available'));
      expect(credits.hasCredits, isTrue);

      expect(credits.sections, hasLength(4));
      expect(credits.sections[0].title, equals('Performed by'));
      expect(credits.sections[0].entries, equals(['Mariah Carey']));
      expect(credits.sections[1].title, equals('Written by'));
      expect(
        credits.sections[1].entries,
        equals(['Mariah Carey', 'Walter Afanasieff']),
      );
      expect(credits.sections[2].title, equals('Produced by'));
      expect(
        credits.sections[2].entries,
        equals(['Mariah Carey', 'Walter Afanasieff']),
      );
      expect(credits.sections[3].title, equals('Music metadata provided by'));
      expect(credits.sections[3].entries, equals(['Columbia']));
    });

    test('parses track_credits_empty fixture without sections', () {
      final raw = jsonDecode(
        File('test/fixtures/track_credits_empty.json').readAsStringSync(),
      );
      final credits = CreditsParser.parse(raw, 'dQw4w9WgXcQ');

      expect(credits, isNotNull);
      expect(credits!.hasCredits, isFalse);
      expect(credits.sections, isEmpty);
      expect(credits.videoId, equals('dQw4w9WgXcQ'));
      expect(credits.title, equals('Never Gonna Give You Up'));
      expect(credits.artists.first.name, equals('Rick Astley'));
      expect(credits.musicVideoType, equals('MUSIC_VIDEO_TYPE_OMV'));
      expect(credits.year, isNull);
    });

    test('parses localized Italian section titles', () {
      final raw = {
        'onResponseReceivedActions': [
          {
            'openPopupAction': {
              'popup': {
                'dismissableDialogRenderer': {
                  'title': 'Riconoscimenti del brano',
                  'sections': [
                    {
                      'dismissableDialogContentSectionRenderer': {
                        'title': {
                          'runs': [
                            {'text': 'Eseguito da'},
                          ],
                        },
                        'subtitle': {
                          'runs': [
                            {'text': 'Mariah Carey'},
                          ],
                        },
                      },
                    },
                    {
                      'dismissableDialogContentSectionRenderer': {
                        'title': {
                          'runs': [
                            {'text': 'Scritto da'},
                          ],
                        },
                        'subtitle': {
                          'runs': [
                            {'text': 'Mariah Carey'},
                            {'text': '\n'},
                            {'text': 'Walter Afanasieff'},
                          ],
                        },
                      },
                    },
                    {
                      'dismissableDialogContentSectionRenderer': {
                        'title': {
                          'runs': [
                            {'text': 'Prodotto da'},
                          ],
                        },
                        'subtitle': {
                          'runs': [
                            {'text': 'Mariah Carey'},
                            {'text': '\n'},
                            {'text': 'Walter Afanasieff'},
                          ],
                        },
                      },
                    },
                    {
                      'dismissableDialogContentSectionRenderer': {
                        'title': {
                          'runs': [
                            {
                              'text':
                                  'Metadati dei contenuti musicali forniti da',
                            },
                          ],
                        },
                        'subtitle': {
                          'runs': [
                            {'text': 'Columbia'},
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
      };

      final credits = CreditsParser.parse(raw, 'fRyhqobl0sk');
      expect(credits, isNotNull);
      expect(credits!.dialogTitle, equals('Riconoscimenti del brano'));
      expect(
        credits.sections.map((s) => s.title).toList(),
        equals([
          'Eseguito da',
          'Scritto da',
          'Prodotto da',
          'Metadati dei contenuti musicali forniti da',
        ]),
      );
    });

    test('returns null on empty or malformed payload', () {
      expect(CreditsParser.parse({}, 'fRyhqobl0sk'), isNull);
      expect(CreditsParser.parse(null, 'fRyhqobl0sk'), isNull);
      expect(CreditsParser.parse({'contents': []}, 'fRyhqobl0sk'), isNull);
    });
  });

  group('SongCredits serialization', () {
    test('toMap / fromMap round-trip preserves all fields', () {
      final original = SongCredits(
        videoId: 'fRyhqobl0sk',
        title: 'All I Want for Christmas Is You',
        dialogTitle: 'Song credits',
        artists: [
          ArtistBasic(
            artistId: 'UCKRnq8aBOCanYlffje7HyvA',
            name: 'Mariah Carey',
          ),
        ],
        thumbnails: [
          ThumbnailFull(
            url: 'https://example.com/a.jpg',
            width: 60,
            height: 60,
          ),
        ],
        year: 1994,
        musicVideoType: 'MUSIC_VIDEO_TYPE_ATV',
        description: 'Lyrics not available',
        sections: const [
          SongCreditSection(
            title: 'Written by',
            entries: ['Mariah Carey', 'Walter Afanasieff'],
          ),
        ],
      );

      final roundTrip = SongCredits.fromMap(original.toMap());
      expect(roundTrip.videoId, equals(original.videoId));
      expect(roundTrip.title, equals(original.title));
      expect(roundTrip.dialogTitle, equals(original.dialogTitle));
      expect(roundTrip.artists.first.name, equals('Mariah Carey'));
      expect(
        roundTrip.artists.first.artistId,
        equals('UCKRnq8aBOCanYlffje7HyvA'),
      );
      expect(
        roundTrip.thumbnails.single.url,
        equals('https://example.com/a.jpg'),
      );
      expect(roundTrip.year, equals(1994));
      expect(roundTrip.musicVideoType, equals('MUSIC_VIDEO_TYPE_ATV'));
      expect(roundTrip.description, equals('Lyrics not available'));
      expect(roundTrip.hasCredits, isTrue);
      expect(roundTrip.sections.single.title, equals('Written by'));
      expect(
        roundTrip.sections.single.entries,
        equals(['Mariah Carey', 'Walter Afanasieff']),
      );
    });
  });

  group('YTMusic.getSongCredits', () {
    test(
      'normalizes MPTC prefix idempotently and rejects invalid ids',
      () async {
        final fixtureBody = File(
          'test/fixtures/track_credits_with_sections.json',
        ).readAsStringSync();
        final seenBodies = <Map<String, dynamic>>[];

        final mockClient = MockClient((request) async {
          seenBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(
            fixtureBody,
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final yt = YTMusic.withClient(httpClient: mockClient);
        await yt.initialize(ytMusicHomeRawHtml: '<html></html>');

        final fromRaw = await yt.getSongCredits('fRyhqobl0sk');
        final fromPrefixed = await yt.getSongCredits('MPTCfRyhqobl0sk');

        expect(fromRaw, isNotNull);
        expect(fromPrefixed, isNotNull);
        expect(seenBodies, hasLength(2));
        expect(seenBodies[0]['browseId'], equals('MPTCfRyhqobl0sk'));
        expect(seenBodies[1]['browseId'], equals('MPTCfRyhqobl0sk'));

        expect(
          () => yt.getSongCredits('invalid-id'),
          throwsA(isA<ArgumentError>()),
        );
        expect(seenBodies, hasLength(2));
      },
    );
  });
}
