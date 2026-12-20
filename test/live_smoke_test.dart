@Tags(['live'])
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:test/test.dart';

void main() {
  final runLive = Platform.environment['YTM_LIVE_TESTS'] == '1';
  final cookies = Platform.environment['YTM_COOKIES']?.trim() ?? '';
  final runMutations = Platform.environment['YTM_LIVE_MUTATIONS'] == '1';

  group(
    'Guest — Live Config & Core APIs',
    () {
      late YTMusic yt;
      late String sampleVideoId;

      setUpAll(() async {
        yt = YTMusic.withClient();
        await yt.initialize(gl: 'US', hl: 'en');
        final songs = await yt.searchSongs('daft punk get lucky', limit: 5);
        expect(songs, isNotEmpty);
        sampleVideoId = songs.first.videoId;
      });

      test('initialize populates live config', () {
        expect(yt.hasInitialized, isTrue);
        expect(yt.config['INNERTUBE_CLIENT_VERSION'], isNotEmpty);
        expect(yt.config['VISITOR_DATA'], isNotEmpty);
      });

      test('home and explore endpoints return valid structures', () async {
        final home = await yt.getHome();
        expect(home.sections, isNotEmpty);

        final moods = await yt.getMoodCategories();
        expect(moods.sections, isNotEmpty);
        final firstList = moods.sections.values.first;
        expect(firstList, isNotEmpty);
        final moodPlaylists = await yt.getMoodPlaylists(firstList.first.params);
        expect(moodPlaylists, isA<List<PlaylistDetailed>>());

        final charts = await yt.getCharts(country: 'US');
        expect(charts.videos, isA<List<ChartPlaylist>>());
        expect(charts.artists, isA<List<ChartArtist>>());

        final newReleases = await yt.getNewReleases();
        expect(
          newReleases.albums.isNotEmpty || newReleases.videos.isNotEmpty,
          isTrue,
        );
      });

      test('search family returns typed results', () async {
        final suggestions = await yt.getSearchSuggestions('daft punk');
        expect(suggestions, isNotEmpty);

        final richSuggestions = await yt.getRichSearchSuggestions('daft punk');
        expect(richSuggestions.queries, isNotEmpty);
        expect(richSuggestions.items, isNotEmpty);

        final all = await yt.search('daft punk', limit: 10);
        expect(all, isNotEmpty);

        final songs = await yt.searchSongs('daft punk get lucky', limit: 5);
        expect(songs, isNotEmpty);
        expect(songs.first.videoId, isNotEmpty);
        expect(songs.first.name, isNotEmpty);
        expect(songs.first.artists, isNotEmpty);

        final videos = await yt.searchVideos('daft punk', limit: 5);
        expect(videos, isNotEmpty);
        expect(videos.first.videoId, isNotEmpty);

        final artists = await yt.searchArtists('daft punk', limit: 5);
        expect(artists, isNotEmpty);
        expect(artists.first.artistId, isNotEmpty);

        final albums = await yt.searchAlbums(
          'random access memories',
          limit: 5,
        );
        expect(albums, isNotEmpty);
        expect(albums.first.albumId, isNotEmpty);
        expect(albums.first.artists, isNotEmpty);

        final playlists = await yt.searchPlaylists('chill', limit: 5);
        expect(playlists, isNotEmpty);
        expect(playlists.first.playlistId, isNotEmpty);

        final podcasts = await yt.searchPodcasts('tech', limit: 5);
        expect(podcasts, isA<List<PodcastDetailed>>());

        final episodes = await yt.searchEpisodes('tech', limit: 5);
        expect(episodes, isA<List<EpisodeDetailed>>());

        final profiles = await yt.searchProfiles('music', limit: 5);
        expect(profiles, isA<List<ProfileDetailed>>());

        final topAlbumResult = await yt.searchWithTopResult(
          'random access memories daft punk',
          limit: 3,
        );
        expect(topAlbumResult.hasTopResult, isTrue);
        expect(topAlbumResult.topResult!.result, isA<AlbumDetailed>());
        final topAlbum = topAlbumResult.topResult!.result as AlbumDetailed;
        expect(topAlbum.albumId, startsWith('MPREb_'));
        expect(topAlbum.playlistId, isNotEmpty);

        final topExplicitResult = await yt.searchWithTopResult(
          'eminem kill you',
          limit: 1,
        );
        expect(topExplicitResult.topResult?.result, isA<SongDetailed>());
        expect(
          (topExplicitResult.topResult!.result as SongDetailed).isExplicit,
          isTrue,
        );

        final topVideoResult = await yt.searchWithTopResult(
          'daft punk get lucky',
          limit: 1,
        );
        expect(topVideoResult.topResult?.result, isA<VideoDetailed>());
        final topVideo = topVideoResult.topResult!.result as VideoDetailed;
        expect(topVideo.viewCount, isNotNull);
        expect(topVideo.viewCount, isNot('Daft Punk'));
        expect(topVideo.viewCount, contains('view'));

        final topPlaylistResult = await yt.searchWithTopResult(
          'daft punk best of playlist',
          limit: 1,
        );
        expect(topPlaylistResult.topResult?.result, isA<PlaylistDetailed>());
        final topPlaylist =
            topPlaylistResult.topResult!.result as PlaylistDetailed;
        expect(topPlaylist.playlistId, isNotEmpty);
        expect(topPlaylist.artists, isNotEmpty);

        final community = await yt.searchCommunityPlaylists(
          'daft punk',
          limit: 3,
        );
        expect(community, isNotEmpty);
        expect(community.first.playlistId, isNotEmpty);
        expect(community.first.artists, isNotEmpty);
        expect(
          community.first.artists.first.name,
          isNot(matches(RegExp(r'^\d'))),
        );

        final featured = await yt.searchFeaturedPlaylists(
          'daft punk',
          limit: 3,
        );
        expect(featured, isNotEmpty);
        expect(featured.first.playlistId, isNotEmpty);
        expect(featured.first.artists, isNotEmpty);
        expect(
          featured.first.artists.first.name,
          isNot(matches(RegExp(r'^\d'))),
        );
      });

      test('song, video, lyrics, timed lyrics, watch, and related', () async {
        final song = await yt.getSong(sampleVideoId);
        expect(song.videoId, equals(sampleVideoId));
        expect(song.name, isNotEmpty);

        final video = await yt.getVideo(sampleVideoId);
        expect(video.videoId, equals(sampleVideoId));
        expect(video.name, isNotEmpty);

        final lyrics = await yt.getLyrics(sampleVideoId);
        if (lyrics != null) {
          expect(lyrics, isNotEmpty);
        }

        final timedLyrics = await yt.getTimedLyrics(sampleVideoId);
        if (timedLyrics != null) {
          expect(timedLyrics.timedLyricsData, isA<List<TimedLyricsData>>());
        }

        final credits = await yt.getSongCredits(sampleVideoId);
        expect(credits, isNotNull);
        expect(credits!.title, isNotEmpty);

        final upNexts = await yt.getUpNexts(sampleVideoId);
        expect(upNexts, isNotEmpty);

        final watch = await yt.getWatchPlaylist(videoId: sampleVideoId);
        expect(watch.tracks, isNotEmpty);

        final tuneChip = watch.chips
            .where((c) => !c.isSelected && c.params != null)
            .firstOrNull;
        if (tuneChip != null) {
          final tuned = await yt.getWatchPlaylist(
            videoId: sampleVideoId,
            playlistId: tuneChip.playlistId,
            params: tuneChip.params,
          );
          expect(tuned.tracks, isNotEmpty);
        }

        if (watch.relatedBrowseId != null) {
          final related = await yt.getSongRelated(watch.relatedBrowseId!);
          expect(related, isA<List<RelatedSection>>());
        }
      });

      test('artist, album, and playlist endpoints', () async {
        final artists = await yt.searchArtists('daft punk', limit: 3);
        expect(artists, isNotEmpty);
        final artistId = artists.first.artistId;

        final artist = await yt.getArtist(artistId);
        expect(artist.artistId, equals(artistId));
        expect(artist.name, isNotEmpty);
        expect(artist.livePerformances, isA<List<VideoDetailed>>());
        expect(artist.playlistsByArtist, isA<List<PlaylistDetailed>>());

        final mariah = await yt.getArtist('UCKRnq8aBOCanYlffje7HyvA');
        expect(mariah.livePerformances, isNotEmpty);
        expect(mariah.playlistsByArtist, isNotEmpty);
        expect(
          mariah.albumsMore?.pageType,
          'MUSIC_PAGE_TYPE_ARTIST_DISCOGRAPHY',
        );

        expect(await yt.getArtistSongs(artistId), isA<List<SongDetailed>>());
        expect(await yt.getArtistAlbums(artistId), isA<List<AlbumDetailed>>());
        expect(await yt.getArtistSingles(artistId), isA<List<AlbumDetailed>>());
        expect(await yt.getArtistVideos(artistId), isA<List<VideoDetailed>>());

        final albums = await yt.searchAlbums(
          'random access memories',
          limit: 3,
        );
        expect(albums, isNotEmpty);
        final album = await yt.getAlbum(albums.first.albumId);
        expect(album.songs, isNotEmpty);
        expect(album.secondSubtitle, isNotNull);
        expect(album.trackCount, greaterThan(0));
        expect(album.durationSeconds, greaterThan(0));

        final ytIt = YTMusic.withClient();
        await ytIt.initialize(gl: 'IT', hl: 'it');
        final albumIt = await ytIt.getAlbum(albums.first.albumId);
        expect(albumIt.secondSubtitle, isNotNull);
        if (albumIt.secondSubtitle!.contains('ora')) {
          expect(albumIt.durationSeconds, greaterThanOrEqualTo(3600));
        }

        final playlistId = album.playlistId;
        if (playlistId.isNotEmpty) {
          final browseId = await yt.getAlbumBrowseId(playlistId);
          expect(browseId, isNotNull);

          final playlist = await yt.getPlaylist(playlistId, limit: 10);
          expect(playlist.playlistId, isNotEmpty);
          expect(playlist.tracks, isNotEmpty);

          final playlistVideos = await yt.getPlaylistVideos(playlistId);
          expect(playlistVideos, isNotEmpty);
        }

        final explore = await yt.getExplore();
        expect(explore.newReleases, isNotEmpty);
        expect(explore.trending, isNotEmpty);
        expect(explore.moods, isNotEmpty);
      });

      test('podcast, episode, and user endpoints', () async {
        var podcasts = await yt.searchPodcasts('lex fridman', limit: 3);
        if (podcasts.isEmpty) {
          podcasts = await yt.searchPodcasts('tech', limit: 3);
        }
        if (podcasts.isNotEmpty) {
          final podcast = await yt.getPodcast(
            podcasts.first.browseId,
            limit: 5,
          );
          expect(podcast.name, isNotEmpty);
          if (podcast.episodes.isNotEmpty) {
            final episode = await yt.getEpisode(podcast.episodes.first.videoId);
            expect(episode.name, isNotEmpty);
          }
        }

        final profiles = await yt.searchProfiles('music', limit: 3);
        if (profiles.isNotEmpty) {
          final user = await yt.getUser(profiles.first.browseId);
          expect(user.name, isNotEmpty);
        }
      });
    },
    skip: runLive
        ? null
        : 'Set YTM_LIVE_TESTS=1 to run live YouTube Music smoke tests',
  );

  group(
    'Signed-in — Read-only Library & Account',
    () {
      late YTMusic yt;
      late String sampleVideoId;

      setUpAll(() async {
        yt = YTMusic.withClient();
        await yt.initialize(cookies: cookies, gl: 'US', hl: 'en');
        final songs = await yt.searchSongs('daft punk get lucky', limit: 3);
        expect(songs, isNotEmpty);
        sampleVideoId = songs.first.videoId;
      });

      test('getAccountInfo returns signed-in profile', () async {
        final account = await yt.getAccountInfo();
        expect(account, isNotNull);
        expect(account!.name, isNotEmpty);
      });

      test('getLibraryPage succeeds across standard library feeds', () async {
        const browseIds = [
          feMusicLibraryLanding,
          feMusicLikedPlaylists,
          feMusicLikedVideos,
          feMusicLikedAlbums,
          feMusicLibraryArtists,
          feMusicLibrarySubscriptions,
          feMusicLibraryPodcasts,
          feMusicHistory,
        ];
        for (final browseId in browseIds) {
          final page = await yt.getLibraryPage(browseId: browseId);
          expect(page.items, isA<List<dynamic>>(), reason: 'Failed: $browseId');
          if (browseId == feMusicHistory) {
            final songs = page.items.whereType<SongDetailed>();
            if (songs.isNotEmpty) {
              expect(
                songs.any((s) => (s.feedbackToken ?? '').isNotEmpty),
                isTrue,
              );
            }
          }
        }
      });

      test('getAddToPlaylistTargets returns editable playlist list', () async {
        final targets = await yt.getAddToPlaylistTargets(sampleVideoId);
        expect(targets, isA<List<PlaylistAddTarget>>());
      });
    },
    skip: !runLive
        ? 'Set YTM_LIVE_TESTS=1 to run live YouTube Music smoke tests'
        : cookies.isEmpty
        ? 'Set YTM_COOKIES to run signed-in live smoke tests'
        : null,
  );

  group(
    'Signed-in — Playlist CRUD Round-Trip',
    () {
      late YTMusic yt;

      setUpAll(() async {
        yt = YTMusic.withClient();
        await yt.initialize(cookies: cookies, gl: 'US', hl: 'en');
      });

      test(
        'create, add, remove, rename, and delete private playlist',
        () async {
          final songs = await yt.searchSongs('daft punk get lucky', limit: 5);
          expect(songs.length, greaterThanOrEqualTo(2));
          final videoId = songs.first.videoId;
          final secondVideoId = songs[1].videoId;
          final title =
              'dart_ytmusic_api smoke ${DateTime.now().millisecondsSinceEpoch}';

          final playlistId = await yt.createPlaylist(
            title,
            privacy: PlaylistPrivacy.private,
            description: 'Temporary smoke test playlist',
          );
          expect(playlistId, isNotEmpty);

          try {
            await yt.addVideosToPlaylist(playlistId, [videoId, secondVideoId]);
            final loaded = await yt.getPlaylist(playlistId, limit: 20);
            expect(loaded.tracks.length, greaterThanOrEqualTo(2));
            final first = loaded.tracks[0];
            final second = loaded.tracks[1];
            expect(first.setVideoId, isNotNull);
            expect(second.setVideoId, isNotNull);

            await yt.movePlaylistVideo(
              playlistId,
              setVideoId: second.setVideoId!,
              beforeSetVideoId: first.setVideoId,
            );
            final afterMove = await yt.getPlaylist(playlistId, limit: 20);
            expect(afterMove.tracks.first.setVideoId, second.setVideoId);

            await yt.movePlaylistVideo(
              playlistId,
              setVideoId: second.setVideoId!,
            );

            await yt.editPlaylist(
              playlistId,
              title: '$title renamed',
              description: 'Updated description',
              privacy: PlaylistPrivacy.unlisted,
            );
            final afterEdit = await yt.getPlaylist(playlistId, limit: 20);
            expect(afterEdit.name, '$title renamed');
            expect(afterEdit.description, 'Updated description');
            expect(afterEdit.privacy, PlaylistPrivacy.unlisted);

            await yt.removeVideoFromPlaylist(
              playlistId,
              setVideoId: first.setVideoId!,
              videoId: first.videoId,
            );
          } finally {
            await yt.deletePlaylist(playlistId);
          }
        },
      );
    },
    skip: !runLive
        ? 'Set YTM_LIVE_TESTS=1 to run live YouTube Music smoke tests'
        : cookies.isEmpty
        ? 'Set YTM_COOKIES to run signed-in live smoke tests'
        : !runMutations
        ? 'Set YTM_LIVE_MUTATIONS=1 to allow temporary private playlist CRUD'
        : null,
  );
}
