// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:dart_ytmusic_api/enums.dart';

class ClientRequestOptions {
  final String? clientName;
  final String? clientVersion;

  ClientRequestOptions({this.clientName, this.clientVersion});
}

class CueRangeMetadata {
  final String id;

  CueRangeMetadata({required this.id});

  factory CueRangeMetadata.fromMap(Map<String, dynamic> json) {
    return CueRangeMetadata(id: json['id'] as String);
  }

  @override
  String toString() => 'CueRangeMetadata(id: $id)';
}

class CueRange {
  final int startTimeMilliseconds;
  final int endTimeMilliseconds;
  final CueRangeMetadata metadata;

  CueRange({
    required this.startTimeMilliseconds,
    required this.endTimeMilliseconds,
    required this.metadata,
  });

  factory CueRange.fromMap(Map<String, dynamic> json) {
    return CueRange(
      startTimeMilliseconds: int.parse(json['startTimeMilliseconds'] as String),
      endTimeMilliseconds: int.parse(json['endTimeMilliseconds'] as String),
      metadata: CueRangeMetadata.fromMap(
        json['metadata'] as Map<String, dynamic>,
      ),
    );
  }

  @override
  String toString() =>
      'CueRange(startTimeMilliseconds: $startTimeMilliseconds, endTimeMilliseconds: $endTimeMilliseconds, metadata: $metadata)';
}

class TimedLyricsData {
  final String? lyricLine;
  final CueRange? cueRange;

  TimedLyricsData({this.lyricLine, required this.cueRange});

  factory TimedLyricsData.fromMap(Map<String, dynamic> json) {
    return TimedLyricsData(
      lyricLine: json['lyricLine'] as String?,
      cueRange: json['cueRange'] == null
          ? null
          : CueRange.fromMap(json['cueRange'] as Map<String, dynamic>),
    );
  }

  @override
  String toString() =>
      'TimedLyricsData(lyricLine: $lyricLine, cueRange: $cueRange)';
}

class TimedLyricsRes {
  final List<TimedLyricsData> timedLyricsData;
  final String sourceMessage;

  TimedLyricsRes({required this.timedLyricsData, required this.sourceMessage});

  factory TimedLyricsRes.fromMap(Map<String, dynamic> map) {
    return TimedLyricsRes(
      timedLyricsData: List<TimedLyricsData>.from(
        (map['timedLyricsData'] as List).map<TimedLyricsData>(
          (x) => TimedLyricsData.fromMap(x as Map<String, dynamic>),
        ),
      ),
      sourceMessage: map['sourceMessage'] as String,
    );
  }

  @override
  String toString() =>
      'TimedLyricsRes(timedLyricsData: $timedLyricsData, sourceMessage: $sourceMessage)';
}

class ThumbnailFull {
  final String url;
  final int width;
  final int height;

  ThumbnailFull({required this.url, required this.width, required this.height});

  // Construtor nomeado para criar uma ThumbnailFull a partir de um mapa
  ThumbnailFull.fromMap(Map<String, dynamic> map)
    : url = map['url'] as String,
      width = map['width'] as int,
      height = map['height'] as int;
}

class ArtistBasic {
  final String? artistId;
  final String name;

  ArtistBasic({this.artistId, required this.name});

  // Construtor nomeado para criar uma ArtistBasic a partir de um mapa
  ArtistBasic.fromMap(Map<String, dynamic> map)
    : artistId = map['artistId'] as String?,
      name = map['name'] as String;

  /// Joins credited names the way YouTube Music does (`A & B`, `A, B & C`).
  static String formatNames(List<ArtistBasic> artists) {
    if (artists.isEmpty) return '';
    if (artists.length == 1) return artists.first.name;
    if (artists.length == 2) {
      return '${artists[0].name} & ${artists[1].name}';
    }
    final head = artists
        .sublist(0, artists.length - 1)
        .map((a) => a.name)
        .join(', ');
    return '$head & ${artists.last.name}';
  }

  @override
  String toString() => 'ArtistBasic(artistId: $artistId, name: $name)';
}

/// Shared credited-artists list plus a deprecated singular getter.
mixin HasArtists {
  List<ArtistBasic> get artists;

  /// First credited artist (YouTube Music's primary credit).
  ///
  /// Use [artists] to read the full collaboration list.
  @Deprecated('Use artists')
  ArtistBasic get artist =>
      artists.isNotEmpty ? artists.first : ArtistBasic(name: '');
}

/// Resolves `artists` / legacy singular `artist` from a serialized map.
List<ArtistBasic> artistsFromMap(Map<String, dynamic> map) {
  final raw = map['artists'];
  if (raw is List && raw.isNotEmpty) {
    return [
      for (final e in raw)
        if (e is Map<String, dynamic>)
          ArtistBasic.fromMap(e)
        else if (e is Map)
          ArtistBasic.fromMap(Map<String, dynamic>.from(e)),
    ];
  }
  // [UpNextsDetails] historically stored one [ArtistBasic] under `artists`.
  if (raw is Map<String, dynamic>) {
    return [ArtistBasic.fromMap(raw)];
  }
  if (raw is Map) {
    return [ArtistBasic.fromMap(Map<String, dynamic>.from(raw))];
  }
  final single = map['artist'];
  if (single is Map<String, dynamic>) {
    return [ArtistBasic.fromMap(single)];
  }
  if (single is Map) {
    return [ArtistBasic.fromMap(Map<String, dynamic>.from(single))];
  }
  return const [];
}

List<ArtistBasic> coalesceArtists({
  List<ArtistBasic>? artists,
  ArtistBasic? artist,
}) {
  if (artists != null && artists.isNotEmpty) return artists;
  if (artist != null) return [artist];
  return const [];
}

class AlbumBasic {
  final String albumId;
  final String name;

  AlbumBasic({required this.albumId, required this.name});

  // Construtor nomeado para criar uma AlbumBasic a partir de um mapa
  AlbumBasic.fromMap(Map<String, dynamic> map)
    : albumId = map['albumId'] as String,
      name = map['name'] as String;

  @override
  String toString() => 'AlbumBasic(albumId: $albumId, name: $name)';
}

class SongDetailed with HasArtists implements SearchResult {
  @override
  final String type;
  final String videoId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final AlbumBasic? album;
  final int? duration;
  final List<ThumbnailFull> thumbnails;
  final String? playCount;
  final String? albumId;

  /// Whether YouTube Music marks this song with the "Explicit" content badge.
  final bool isExplicit;

  /// Whether this row can be played.
  ///
  /// `false` when YouTube Music greys out the list item
  /// (`MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT`). Metadata may still be
  /// present. Defaults to `true` when the signal is absent.
  final bool isPlayable;

  /// Catalog [videoId] from the album browse row when [videoId] was replaced
  /// by [YTMusic.resolvePlayableVideoId] (YouTube Music canonical redirect).
  final String? originalVideoId;

  /// Innertube `musicVideoType` (e.g. `MUSIC_VIDEO_TYPE_ATV`, `MUSIC_VIDEO_TYPE_OMV`),
  /// or `null` when absent from the response.
  final String? musicVideoType;

  /// Feedback token to remove this item from YouTube Music history
  /// (populated on `FEmusic_history`), if available.
  final String? feedbackToken;

  SongDetailed({
    required this.type,
    required this.videoId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    this.album,
    this.duration,
    required this.thumbnails,
    this.playCount,
    this.albumId,
    this.isExplicit = false,
    this.isPlayable = true,
    this.originalVideoId,
    this.musicVideoType,
    this.feedbackToken,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  SongDetailed.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      videoId = map['videoId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      album = map['album'] != null ? AlbumBasic.fromMap(map['album']) : null,
      duration = map['duration'] as int?,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      playCount = map['playCount'] as String?,
      albumId = map['albumId'] as String?,
      isExplicit = map['isExplicit'] as bool? ?? false,
      isPlayable = map['isPlayable'] as bool? ?? true,
      originalVideoId = map['originalVideoId'] as String?,
      musicVideoType = map['musicVideoType'] as String?,
      feedbackToken = map['feedbackToken'] as String?;

  /// Copy with optional field overrides (used when resolving playable ids).
  SongDetailed copyWith({
    String? videoId,
    bool? isPlayable,
    String? originalVideoId,
    String? musicVideoType,
    String? feedbackToken,
  }) {
    return SongDetailed(
      type: type,
      videoId: videoId ?? this.videoId,
      name: name,
      artists: artists,
      album: album,
      duration: duration,
      thumbnails: thumbnails,
      playCount: playCount,
      albumId: albumId,
      isExplicit: isExplicit,
      isPlayable: isPlayable ?? this.isPlayable,
      originalVideoId: originalVideoId ?? this.originalVideoId,
      musicVideoType: musicVideoType ?? this.musicVideoType,
      feedbackToken: feedbackToken ?? this.feedbackToken,
    );
  }
}

class VideoDetailed with HasArtists implements SearchResult {
  @override
  final String type;
  final String videoId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final int? duration;
  final List<ThumbnailFull> thumbnails;
  final String? viewCount;

  /// Whether YouTube Music marks this video with the "Explicit" content badge.
  final bool isExplicit;

  /// Whether this row can be played.
  ///
  /// `false` when YouTube Music greys out the list item
  /// (`MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT`). Metadata may still be
  /// present. Defaults to `true` when the signal is absent.
  final bool isPlayable;

  /// Playlist item token (`playlistItemData.setVideoId`) used to remove or
  /// reorder this entry in an editable YouTube Music playlist.
  final String? setVideoId;

  /// Innertube `musicVideoType` (e.g. `MUSIC_VIDEO_TYPE_ATV`, `MUSIC_VIDEO_TYPE_OMV`),
  /// or `null` when absent from the response.
  final String? musicVideoType;

  VideoDetailed({
    required this.type,
    required this.videoId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    this.duration,
    required this.thumbnails,
    this.viewCount,
    this.isExplicit = false,
    this.isPlayable = true,
    this.setVideoId,
    this.musicVideoType,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  VideoDetailed.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      videoId = map['videoId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      duration = map['duration'] as int?,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      viewCount = map['viewCount'] as String?,
      isExplicit = map['isExplicit'] as bool? ?? false,
      isPlayable = map['isPlayable'] as bool? ?? true,
      setVideoId = map['setVideoId'] as String?,
      musicVideoType = map['musicVideoType'] as String?;
}

class ArtistDetailed implements SearchResult {
  final String artistId;
  final String name;
  @override
  final String type;
  final List<ThumbnailFull> thumbnails;
  final String? monthlyListeners;

  ArtistDetailed({
    required this.artistId,
    required this.name,
    required this.type,
    required this.thumbnails,
    this.monthlyListeners,
  });

  ArtistDetailed.fromMap(Map<String, dynamic> map)
    : artistId = map['artistId'] as String,
      name = map['name'] as String,
      type = map['type'] as String,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      monthlyListeners = map['monthlyListeners'] as String?;
}

class AlbumDetailed with HasArtists implements SearchResult {
  @override
  final String type;
  final String albumId;
  final String playlistId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final int? year;
  final List<ThumbnailFull> thumbnails;

  /// Whether YouTube Music marks this album with the "Explicit" content badge.
  final bool isExplicit;

  AlbumDetailed({
    required this.type,
    required this.albumId,
    required this.playlistId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    this.year,
    required this.thumbnails,
    this.isExplicit = false,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  // Construtor nomeado para criar uma AlbumDetailed a partir de um mapa
  AlbumDetailed.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      albumId = map['albumId'] as String,
      playlistId = map['playlistId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      year = map['year'] as int?,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      isExplicit = map['isExplicit'] as bool? ?? false;
}

class PlaylistDetailed with HasArtists implements SearchResult {
  @override
  final String type;
  final String playlistId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final List<ThumbnailFull> thumbnails;

  /// Whether YouTube Music marks this playlist with the "Explicit" content badge.
  final bool isExplicit;

  PlaylistDetailed({
    required this.type,
    required this.playlistId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    required this.thumbnails,
    this.isExplicit = false,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  // Construtor nomeado para criar uma PlaylistDetailed a partir de um mapa
  PlaylistDetailed.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      playlistId = map['playlistId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      isExplicit = map['isExplicit'] as bool? ?? false;
}

class SongFull with HasArtists implements SearchResult {
  @override
  final String type;
  final String videoId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final int duration;
  final List<ThumbnailFull> thumbnails;
  final List<dynamic> formats;
  final List<dynamic> adaptiveFormats;
  final int? viewCount;
  final String? channelId;
  final String? publishDate;
  final String? category;
  final AlbumBasic? album;

  /// Whether YouTube Music marks this song with the "Explicit" content badge.
  ///
  /// Derived from the `/next` (watch queue) lookup already performed
  /// internally by [YTMusic.getSong] to resolve [album], since the `/player`
  /// endpoint itself does not expose explicit-content badges.
  final bool isExplicit;

  /// Viewer's current rating (`like`, `dislike`, `indifferent`) from `/next`,
  /// or `null` when unavailable (e.g., signed-out session).
  final LikeStatus? likeStatus;

  /// Innertube `musicVideoType` from `/player` or `/next`, or `null` when absent.
  final String? musicVideoType;

  SongFull({
    required this.type,
    required this.videoId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    required this.duration,
    required this.thumbnails,
    required this.formats,
    required this.adaptiveFormats,
    this.viewCount,
    this.channelId,
    this.publishDate,
    this.category,
    this.album,
    this.isExplicit = false,
    this.likeStatus,
    this.musicVideoType,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  SongFull.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      videoId = map['videoId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      duration = map['duration'] as int,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      formats = map['formats'] as List<dynamic>,
      adaptiveFormats = map['adaptiveFormats'] as List<dynamic>,
      viewCount = map['viewCount'] as int?,
      channelId = map['channelId'] as String?,
      publishDate = map['publishDate'] as String?,
      category = map['category'] as String?,
      album = map['album'] != null ? AlbumBasic.fromMap(map['album']) : null,
      isExplicit = map['isExplicit'] as bool? ?? false,
      likeStatus = switch (map['likeStatus']?.toString().toUpperCase()) {
        'LIKE' => LikeStatus.like,
        'DISLIKE' => LikeStatus.dislike,
        'INDIFFERENT' => LikeStatus.indifferent,
        _ => null,
      },
      musicVideoType = map['musicVideoType'] as String?;

  @override
  String toString() {
    return 'SongFull(type: $type, videoId: $videoId, name: $name, artists: $artists, duration: $duration, thumbnails: $thumbnails, formats: $formats, adaptiveFormats: $adaptiveFormats, album: $album)';
  }
}

class VideoFull with HasArtists {
  final String type;
  final String videoId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final int duration;
  final List<ThumbnailFull> thumbnails;
  final bool unlisted;
  final bool familySafe;
  final bool paid;
  final List<String> tags;
  final int? viewCount;
  final String? publishDate;
  final String? category;
  final String? uploadDate;
  final String? musicVideoType;

  /// Whether YouTube Music marks this video with the "Explicit" content badge.
  final bool isExplicit;

  VideoFull({
    required this.type,
    required this.videoId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    required this.duration,
    required this.thumbnails,
    required this.unlisted,
    required this.familySafe,
    required this.paid,
    required this.tags,
    this.viewCount,
    this.publishDate,
    this.category,
    this.uploadDate,
    this.musicVideoType,
    this.isExplicit = false,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  VideoFull.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      videoId = map['videoId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      duration = map['duration'] as int,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      unlisted = map['unlisted'] as bool,
      familySafe = map['familySafe'] as bool,
      paid = map['paid'] as bool,
      tags = (map['tags'] as List).cast<String>(),
      viewCount = map['viewCount'] as int?,
      publishDate = map['publishDate'] as String?,
      category = map['category'] as String?,
      uploadDate = map['uploadDate'] as String?,
      musicVideoType = map['musicVideoType'] as String?,
      isExplicit = map['isExplicit'] as bool? ?? false;
}

class ArtistFull implements SearchResult {
  final String artistId;
  final String name;
  @override
  final String type;
  final List<ThumbnailFull> thumbnails;
  final List<SongDetailed> topSongs;
  final List<AlbumDetailed> topAlbums;
  final List<AlbumDetailed> topSingles;

  /// Video carousel entries, including [livePerformances] for compatibility.
  final List<VideoDetailed> topVideos;

  /// Dedicated `Live performances` carousel, separate from [topVideos].
  final List<VideoDetailed> livePerformances;

  /// Playlist carousel entries, including [playlistsByArtist] for compatibility.
  final List<PlaylistDetailed> featuredOn;

  /// Dedicated `Playlists by <Artist>` carousel, separate from [featuredOn].
  final List<PlaylistDetailed> playlistsByArtist;
  final List<ArtistDetailed> similarArtists;

  /// Browse target of the `Albums` carousel "More" button.
  final ArtistBrowseMore? albumsMore;

  /// Browse target of the `Singles & EPs` carousel "More" button.
  final ArtistBrowseMore? singlesMore;

  /// Browse target of the `Videos` carousel "More" button.
  final ArtistBrowseMore? videosMore;

  /// Browse target of the `Live performances` carousel "More" button.
  final ArtistBrowseMore? livePerformancesMore;

  /// Browse target of the `Playlists by <Artist>` carousel "More" button.
  final ArtistBrowseMore? playlistsByArtistMore;
  final String? subscriberCount;
  final String? monthlyListeners;
  final String? totalViews;
  final String? description;
  final String? channelId;

  /// Watch playlist id for artist radio (`RDEM…`), from the header radio button.
  final String? radioId;

  /// Watch playlist id for artist shuffle (`RDAO…`), from the header shuffle button.
  final String? shuffleId;

  /// Whether the signed-in viewer is subscribed to this artist, or `null` when unknown/guest.
  final bool? isSubscribed;

  ArtistFull({
    required this.artistId,
    required this.name,
    required this.type,
    required this.thumbnails,
    required this.topSongs,
    required this.topAlbums,
    required this.topSingles,
    required this.topVideos,
    this.livePerformances = const [],
    required this.featuredOn,
    this.playlistsByArtist = const [],
    required this.similarArtists,
    this.albumsMore,
    this.singlesMore,
    this.videosMore,
    this.livePerformancesMore,
    this.playlistsByArtistMore,
    this.subscriberCount,
    this.monthlyListeners,
    this.totalViews,
    this.description,
    this.channelId,
    this.radioId,
    this.shuffleId,
    this.isSubscribed,
  });

  ArtistFull.fromMap(Map<String, dynamic> map)
    : artistId = map['artistId'] as String,
      name = map['name'] as String,
      type = map['type'] as String,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      topSongs = (map['topSongs'] as List)
          .map((item) => SongDetailed.fromMap(item))
          .toList(),
      topAlbums = (map['topAlbums'] as List)
          .map((item) => AlbumDetailed.fromMap(item))
          .toList(),
      topSingles = (map['topSingles'] as List)
          .map((item) => AlbumDetailed.fromMap(item))
          .toList(),
      topVideos = (map['topVideos'] as List)
          .map((item) => VideoDetailed.fromMap(item))
          .toList(),
      livePerformances = map['livePerformances'] != null
          ? (map['livePerformances'] as List)
                .map((item) => VideoDetailed.fromMap(item))
                .toList()
          : [],
      featuredOn = (map['featuredOn'] as List)
          .map((item) => PlaylistDetailed.fromMap(item))
          .toList(),
      playlistsByArtist = map['playlistsByArtist'] != null
          ? (map['playlistsByArtist'] as List)
                .map((item) => PlaylistDetailed.fromMap(item))
                .toList()
          : [],
      similarArtists = (map['similarArtists'] as List)
          .map((item) => ArtistDetailed.fromMap(item))
          .toList(),
      albumsMore = map['albumsMore'] != null
          ? ArtistBrowseMore.fromMap(map['albumsMore'])
          : null,
      singlesMore = map['singlesMore'] != null
          ? ArtistBrowseMore.fromMap(map['singlesMore'])
          : null,
      videosMore = map['videosMore'] != null
          ? ArtistBrowseMore.fromMap(map['videosMore'])
          : null,
      livePerformancesMore = map['livePerformancesMore'] != null
          ? ArtistBrowseMore.fromMap(map['livePerformancesMore'])
          : null,
      playlistsByArtistMore = map['playlistsByArtistMore'] != null
          ? ArtistBrowseMore.fromMap(map['playlistsByArtistMore'])
          : null,
      subscriberCount = map['subscriberCount'] as String?,
      monthlyListeners = map['monthlyListeners'] as String?,
      totalViews = map['totalViews'] as String?,
      description = map['description'] as String?,
      channelId = map['channelId'] as String?,
      radioId = map['radioId'] as String?,
      shuffleId = map['shuffleId'] as String?,
      isSubscribed = map['isSubscribed'] as bool?;
}

/// Browse target of an artist carousel "More" button.
class ArtistBrowseMore {
  final String title;
  final String browseId;
  final String? params;
  final String? pageType;

  const ArtistBrowseMore({
    required this.title,
    required this.browseId,
    this.params,
    this.pageType,
  });

  factory ArtistBrowseMore.fromMap(Map<String, dynamic> map) {
    return ArtistBrowseMore(
      title: map['title'] as String? ?? '',
      browseId: map['browseId'] as String? ?? '',
      params: map['params'] as String?,
      pageType: map['pageType'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    'browseId': browseId,
    if (params != null) 'params': params,
    if (pageType != null) 'pageType': pageType,
  };
}

class AlbumFull with HasArtists {
  final String type;
  final String albumId;
  final String playlistId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final int? year;
  final List<ThumbnailFull> thumbnails;
  List<SongDetailed> songs;
  final List<AlbumDetailed> relatedReleases;

  /// Whether YouTube Music marks this album with the "Explicit" content badge.
  final bool isExplicit;

  /// The album description shown on its YouTube Music page, if any.
  final String? description;

  /// Whether this album is saved in the signed-in viewer's library, or `null` when unknown.
  final bool? isSaved;

  /// Raw header `secondSubtitle` text (e.g. `19 songs • 1 hour, 17 minutes`).
  final String? secondSubtitle;

  /// Track count from the album header `secondSubtitle`.
  final int? trackCount;

  /// Total album duration in seconds from the album header `secondSubtitle`.
  final int? durationSeconds;

  AlbumFull({
    required this.type,
    required this.albumId,
    required this.playlistId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    this.year,
    required this.thumbnails,
    required this.songs,
    required this.relatedReleases,
    this.isExplicit = false,
    this.description,
    this.isSaved,
    this.secondSubtitle,
    this.trackCount,
    this.durationSeconds,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  AlbumFull.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      albumId = map['albumId'] as String,
      playlistId = map['playlistId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      year = map['year'] as int?,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      songs = (map['songs'] as List)
          .map((item) => SongDetailed.fromMap(item))
          .toList(),
      relatedReleases = map['relatedReleases'] != null
          ? (map['relatedReleases'] as List)
                .map((item) => AlbumDetailed.fromMap(item))
                .toList()
          : [],
      isExplicit = map['isExplicit'] as bool? ?? false,
      description = map['description'] as String?,
      isSaved = map['isSaved'] as bool?,
      secondSubtitle = map['secondSubtitle'] as String?,
      trackCount = map['trackCount'] as int?,
      durationSeconds = map['durationSeconds'] as int?;
}

class PlaylistFull with HasArtists {
  final String type;
  final String playlistId;
  final String name;
  @override
  final List<ArtistBasic> artists;
  final int videoCount;
  final List<ThumbnailFull> thumbnails;

  /// Whether YouTube Music marks this playlist with the "Explicit" content badge.
  final bool isExplicit;

  /// The playlist description shown on its YouTube Music page, if any.
  final String? description;

  /// Tracks loaded with the playlist (first page + continuations up to [YTMusic.getPlaylist] limit).
  final List<VideoDetailed> tracks;

  /// Whether this playlist is saved in the signed-in viewer's library, or `null` when unknown.
  final bool? isSaved;

  /// Whether the signed-in viewer owns/can edit this playlist.
  final bool isEditable;

  /// Outer continuation token for loading playlist track suggestions, if present.
  final String? suggestionsContinuation;

  /// Visibility of this playlist (`PUBLIC`, `UNLISTED`, `PRIVATE`), when
  /// exposed by an editable playlist header.
  final PlaylistPrivacy? privacy;

  PlaylistFull({
    required this.type,
    required this.playlistId,
    required this.name,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    required this.videoCount,
    required this.thumbnails,
    this.isExplicit = false,
    this.description,
    this.tracks = const [],
    this.isSaved,
    this.isEditable = false,
    this.suggestionsContinuation,
    this.privacy,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  // Construtor nomeado para criar uma PlaylistFull a partir de um mapa
  PlaylistFull.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      playlistId = map['playlistId'] as String,
      name = map['name'] as String,
      artists = artistsFromMap(map),
      videoCount = map['videoCount'] as int,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      isExplicit = map['isExplicit'] as bool? ?? false,
      description = map['description'] as String?,
      tracks = map['tracks'] != null
          ? (map['tracks'] as List)
                .map((item) => VideoDetailed.fromMap(item))
                .toList()
          : const [],
      isSaved = map['isSaved'] as bool?,
      isEditable = map['isEditable'] as bool? ?? false,
      suggestionsContinuation = map['suggestionsContinuation'] as String?,
      privacy = map['privacy'] is PlaylistPrivacy
          ? map['privacy'] as PlaylistPrivacy
          : PlaylistPrivacy.fromWireValue(map['privacy'] as String?);
}

/// Suggested tracks for an editable YouTube Music playlist plus an optional
/// continuation/reload token for fetching a fresh batch.
class PlaylistSuggestionsResult {
  final List<VideoDetailed> tracks;
  final String? continuation;

  const PlaylistSuggestionsResult({required this.tracks, this.continuation});
}

// SearchResult é uma union de vários tipos, então é uma interface
abstract class SearchResult {
  String get type;
}

class SongDetailedSearchResult implements SearchResult {
  @override
  final String type = 'SONG';
  final SongDetailed songDetailed;

  SongDetailedSearchResult({required this.songDetailed});
}

class VideoDetailedSearchResult implements SearchResult {
  @override
  final String type = 'VIDEO';
  final VideoDetailed videoDetailed;

  VideoDetailedSearchResult({required this.videoDetailed});
}

class AlbumDetailedSearchResult implements SearchResult {
  @override
  final String type = 'ALBUM';
  final AlbumDetailed albumDetailed;

  AlbumDetailedSearchResult({required this.albumDetailed});
}

class ArtistDetailedSearchResult implements SearchResult {
  @override
  final String type = 'ARTIST';
  final ArtistDetailed artistDetailed;

  ArtistDetailedSearchResult({required this.artistDetailed});
}

class PlaylistDetailedSearchResult implements SearchResult {
  @override
  final String type = 'PLAYLIST';
  final PlaylistDetailed playlistDetailed;

  PlaylistDetailedSearchResult({required this.playlistDetailed});
}

class PodcastDetailed implements SearchResult {
  @override
  final String type;
  final String browseId;
  final String name;
  final String? author;
  final List<ThumbnailFull> thumbnails;

  PodcastDetailed({
    required this.type,
    required this.browseId,
    required this.name,
    this.author,
    required this.thumbnails,
  });
}

class EpisodeDetailed implements SearchResult {
  @override
  final String type;
  final String videoId;
  final String name;
  final String? date;
  final String? podcastName;
  final String? podcastId;
  final List<ThumbnailFull> thumbnails;

  EpisodeDetailed({
    required this.type,
    required this.videoId,
    required this.name,
    this.date,
    this.podcastName,
    this.podcastId,
    required this.thumbnails,
  });
}

class ProfileDetailed implements SearchResult {
  @override
  final String type;
  final String browseId;
  final String name;
  final String? handle;
  final List<ThumbnailFull> thumbnails;

  ProfileDetailed({
    required this.type,
    required this.browseId,
    required this.name,
    this.handle,
    required this.thumbnails,
  });
}

class NewReleasesResult {
  final List<AlbumDetailed> albums;
  final List<VideoDetailed> videos;

  NewReleasesResult({required this.albums, required this.videos});
}

/// Aggregated discovery payload from YouTube Music's Explore hub
/// (`FEmusic_explore`).
class ExploreResult {
  final List<AlbumDetailed> newReleases;
  final List<VideoDetailed> newVideos;
  final List<SongDetailed> trending;
  final String? trendingPlaylistId;
  final String? trendingTitle;
  final List<MoodCategory> moods;

  const ExploreResult({
    this.newReleases = const [],
    this.newVideos = const [],
    this.trending = const [],
    this.trendingPlaylistId,
    this.trendingTitle,
    this.moods = const [],
  });
}

/// Episode row on a podcast page (`musicMultiRowListItemRenderer`).
class PodcastEpisode {
  final String videoId;
  final String browseId;
  final String name;
  final String? description;
  final String? duration;
  final String? date;
  final int? index;
  final List<ThumbnailFull> thumbnails;

  PodcastEpisode({
    required this.videoId,
    required this.browseId,
    required this.name,
    this.description,
    this.duration,
    this.date,
    this.index,
    required this.thumbnails,
  });
}

class PodcastFull {
  final String type;
  final String browseId;
  final String name;
  final ArtistBasic? author;
  final String? description;
  final List<ThumbnailFull> thumbnails;
  final List<PodcastEpisode> episodes;

  PodcastFull({
    this.type = 'PODCAST',
    required this.browseId,
    required this.name,
    this.author,
    this.description,
    required this.thumbnails,
    required this.episodes,
  });
}

class EpisodeFull {
  final String type;
  final String videoId;
  final String browseId;
  final String name;
  final String? date;
  final String? duration;
  final String? description;
  final String? podcastId;
  final String? podcastName;
  final List<ThumbnailFull> thumbnails;

  EpisodeFull({
    this.type = 'EPISODE',
    required this.videoId,
    required this.browseId,
    required this.name,
    this.date,
    this.duration,
    this.description,
    this.podcastId,
    this.podcastName,
    required this.thumbnails,
  });
}

class UserFull {
  final String name;
  final String channelId;
  final String? subscriberCount;
  final List<VideoDetailed> videos;
  final List<PlaylistDetailed> playlists;
  final String? videosParams;
  final String? playlistsParams;

  UserFull({
    required this.name,
    required this.channelId,
    this.subscriberCount,
    required this.videos,
    required this.playlists,
    this.videosParams,
    this.playlistsParams,
  });
}

// Factory per creare un SearchResult a partire da un mapa
SearchResult createSearchResultFromMap(Map<String, dynamic> map) {
  switch (map['type']) {
    case 'SONG':
      return SongDetailedSearchResult(songDetailed: SongDetailed.fromMap(map));
    case 'VIDEO':
      return VideoDetailedSearchResult(
        videoDetailed: VideoDetailed.fromMap(map),
      );
    case 'ALBUM':
      return AlbumDetailedSearchResult(
        albumDetailed: AlbumDetailed.fromMap(map),
      );
    case 'ARTIST':
      return ArtistDetailedSearchResult(
        artistDetailed: ArtistDetailed.fromMap(map),
      );
    case 'PLAYLIST':
      return PlaylistDetailedSearchResult(
        playlistDetailed: PlaylistDetailed.fromMap(map),
      );
    case 'PODCAST':
      return PodcastDetailed(
        type: 'PODCAST',
        browseId: map['browseId'] as String,
        name: map['name'] as String,
        author: map['author'] as String?,
        thumbnails: (map['thumbnails'] as List)
            .map((item) => ThumbnailFull.fromMap(item))
            .toList(),
      );
    case 'EPISODE':
      return EpisodeDetailed(
        type: 'EPISODE',
        videoId: map['videoId'] as String,
        name: map['name'] as String,
        date: map['date'] as String?,
        podcastName: map['podcastName'] as String?,
        podcastId: map['podcastId'] as String?,
        thumbnails: (map['thumbnails'] as List)
            .map((item) => ThumbnailFull.fromMap(item))
            .toList(),
      );
    case 'PROFILE':
      return ProfileDetailed(
        type: 'PROFILE',
        browseId: map['browseId'] as String,
        name: map['name'] as String,
        handle: map['handle'] as String?,
        thumbnails: (map['thumbnails'] as List)
            .map((item) => ThumbnailFull.fromMap(item))
            .toList(),
      );
    default:
      throw ArgumentError('Tipo inválido para SearchResult: ${map['type']}');
  }
}

class UpNextsDetails with HasArtists {
  final String type;
  final String videoId;
  final String title;
  @override
  final List<ArtistBasic> artists;
  final AlbumBasic? album;
  final int duration;
  final List<ThumbnailFull> thumbnails;

  /// Whether YouTube Music marks this queued song with the "Explicit" content badge.
  final bool isExplicit;

  /// Innertube `musicVideoType`, or `null` when absent.
  final String? musicVideoType;

  UpNextsDetails({
    required this.type,
    required this.videoId,
    required this.title,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    this.album,
    required this.duration,
    required this.thumbnails,
    this.isExplicit = false,
    this.musicVideoType,
  }) : artists = coalesceArtists(artists: artists, artist: artist);

  // Construtor nomeado para criar uma UpNextsDetails a partir de um mapa
  UpNextsDetails.fromMap(Map<String, dynamic> map)
    : type = map['type'] as String,
      videoId = map['videoId'] as String,
      title = map['title'] as String,
      artists = artistsFromMap(map),
      album = map['album'] != null ? AlbumBasic.fromMap(map['album']) : null,
      duration = map['duration'] as int,
      thumbnails = (map['thumbnails'] as List)
          .map((item) => ThumbnailFull.fromMap(item))
          .toList(),
      isExplicit = map['isExplicit'] as bool? ?? false,
      musicVideoType = map['musicVideoType'] as String?;

  @override
  String toString() {
    return 'UpNextsDetails(type: $type, videoId: $videoId, title: $title, artists: $artists, album: $album, duration: $duration, thumbnails: $thumbnails, isExplicit: $isExplicit, musicVideoType: $musicVideoType)';
  }
}

class HomeSection {
  final String title;
  final List<dynamic> contents;
  final String? shelfId;
  final String? browseId;
  final String? browseParams;

  HomeSection({
    required this.title,
    required this.contents,
    this.shelfId,
    this.browseId,
    this.browseParams,
  });

  HomeSection.fromMap(Map<String, dynamic> map)
    : title = map['title'] as String,
      contents = map['contents'] as List<dynamic>,
      shelfId = map['shelfId'] as String?,
      browseId = map['browseId'] as String?,
      browseParams = map['browseParams'] as String?;
}

class BrowseChip {
  final String title;
  final String params;
  final bool isSelected;

  BrowseChip({
    required this.title,
    required this.params,
    required this.isSelected,
  });

  factory BrowseChip.fromMap(Map<String, dynamic> map) {
    final renderer = map['chipCloudChipRenderer'];
    if (renderer is! Map) {
      return BrowseChip(title: '', params: '', isSelected: false);
    }
    final text = renderer['text'];
    var title = '';
    if (text is Map) {
      final runs = text['runs'];
      if (runs is List && runs.isNotEmpty && runs.first is Map) {
        title = runs.first['text']?.toString() ?? '';
      } else if (text['simpleText'] is String) {
        title = text['simpleText'] as String;
      }
    } else if (text is String) {
      title = text;
    }
    final navigation = renderer['navigationEndpoint'];
    final browse = navigation is Map ? navigation['browseEndpoint'] : null;
    final params = browse is Map && browse['params'] is String
        ? browse['params'] as String
        : '';
    return BrowseChip(
      title: title,
      params: params,
      isSelected: renderer['isSelected'] as bool? ?? false,
    );
  }
}

class BrowseHomeResult {
  final List<BrowseChip> chips;
  final List<HomeSection> sections;
  final String? backgroundUrl;

  BrowseHomeResult({
    required this.chips,
    required this.sections,
    this.backgroundUrl,
  });
}

class WatchTrack with HasArtists {
  final String videoId;
  final String title;
  @override
  final List<ArtistBasic> artists;
  final AlbumBasic? album;
  final int duration;
  final List<ThumbnailFull> thumbnails;
  final bool isExplicit;
  final String? musicVideoType;
  final WatchTrack? counterpart;

  WatchTrack({
    required this.videoId,
    required this.title,
    List<ArtistBasic>? artists,
    @Deprecated('Use artists') ArtistBasic? artist,
    this.album,
    required this.duration,
    required this.thumbnails,
    this.isExplicit = false,
    this.musicVideoType,
    this.counterpart,
  }) : artists = coalesceArtists(artists: artists, artist: artist);
}

/// A radio / queue tuner chip shown above the Up Next watch queue
/// (e.g. `All`, `Popular`, `Discover`, `Deep cuts`).
class WatchQueueChip {
  final String title;
  final String? playlistId;
  final String? params;
  final bool isSelected;
  final String? uniqueId;

  const WatchQueueChip({
    required this.title,
    this.playlistId,
    this.params,
    this.isSelected = false,
    this.uniqueId,
  });

  factory WatchQueueChip.fromMap(Map<String, dynamic> map) {
    return WatchQueueChip(
      title: (map['title'] as String?) ?? '',
      playlistId: map['playlistId'] as String?,
      params: map['params'] as String?,
      isSelected: (map['isSelected'] as bool?) ?? false,
      uniqueId: map['uniqueId'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    if (playlistId != null) 'playlistId': playlistId,
    if (params != null) 'params': params,
    'isSelected': isSelected,
    if (uniqueId != null) 'uniqueId': uniqueId,
  };
}

class WatchPlaylistResult {
  final List<WatchTrack> tracks;
  final String? playlistId;
  final String? lyricsBrowseId;
  final String? relatedBrowseId;
  final List<WatchQueueChip> chips;

  WatchPlaylistResult({
    required this.tracks,
    this.playlistId,
    this.lyricsBrowseId,
    this.relatedBrowseId,
    this.chips = const [],
  });
}

class RelatedSection {
  final String title;
  final List<dynamic> contents;

  RelatedSection({required this.title, required this.contents});
}

class MoodCategory {
  final String title;
  final String params;

  MoodCategory({required this.title, required this.params});
}

class MoodCategoriesResult {
  final Map<String, List<MoodCategory>> sections;

  MoodCategoriesResult({required this.sections});
}

class ChartPlaylist {
  final String title;
  final String playlistId;
  final List<ThumbnailFull> thumbnails;

  ChartPlaylist({
    required this.title,
    required this.playlistId,
    required this.thumbnails,
  });
}

class ChartArtist {
  final String title;
  final String browseId;
  final String? subscribers;
  final List<ThumbnailFull> thumbnails;
  final String? rank;
  final String? trend;

  ChartArtist({
    required this.title,
    required this.browseId,
    this.subscribers,
    required this.thumbnails,
    this.rank,
    this.trend,
  });
}

class ChartsCountries {
  final String selected;
  final List<String> options;

  ChartsCountries({required this.selected, required this.options});
}

class ChartsResult {
  final ChartsCountries countries;
  final List<ChartPlaylist> videos;
  final List<ChartArtist> artists;
  final List<ChartPlaylist>? daily;
  final List<ChartPlaylist>? weekly;
  final List<ChartPlaylist>? genres;
  final List<ChartPlaylist>? languages;

  ChartsResult({
    required this.countries,
    required this.videos,
    required this.artists,
    this.daily,
    this.weekly,
    this.genres,
    this.languages,
  });
}

/// Signed-in YouTube Music account card from `account/account_menu`.
class AccountInfo {
  final String name;
  final String? email;
  final String? channelHandle;
  final String? photoUrl;

  AccountInfo({
    required this.name,
    this.email,
    this.channelHandle,
    this.photoUrl,
  });

  Map<String, dynamic> toMap() => {
    'name': name,
    if (email != null) 'email': email,
    if (channelHandle != null) 'channelHandle': channelHandle,
    if (photoUrl != null) 'photoUrl': photoUrl,
  };

  static AccountInfo? fromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final name = map['name']?.toString();
    if (name == null || name.isEmpty) return null;
    return AccountInfo(
      name: name,
      email: map['email']?.toString(),
      channelHandle: map['channelHandle']?.toString(),
      photoUrl: map['photoUrl']?.toString(),
    );
  }

  /// Parses [activeAccountHeaderRenderer]; returns `null` when guest/stale.
  static AccountInfo? fromAccountMenu(dynamic data) {
    final header = _firstMap(data, 'activeAccountHeaderRenderer');
    if (header == null) return null;
    final name = _accountText(header['accountName']);
    if (name == null || name.isEmpty) return null;
    final email = _accountText(header['email']);
    final handle = _accountText(header['channelHandle']);
    String? photoUrl;
    final photo = header['accountPhoto'];
    if (photo is Map) {
      final thumbs = photo['thumbnails'];
      if (thumbs is List && thumbs.isNotEmpty) {
        final last = thumbs.last;
        if (last is Map && last['url'] is String) {
          photoUrl = last['url'] as String;
        }
      }
    }
    return AccountInfo(
      name: name,
      email: email,
      channelHandle: handle,
      photoUrl: photoUrl,
    );
  }

  static Map<String, dynamic>? _firstMap(dynamic data, String key) {
    if (data is Map && data[key] is Map) {
      return Map<String, dynamic>.from(data[key] as Map);
    }
    if (data is Map) {
      for (final value in data.values) {
        final found = _firstMap(value, key);
        if (found != null) return found;
      }
    } else if (data is List) {
      for (final value in data) {
        final found = _firstMap(value, key);
        if (found != null) return found;
      }
    }
    return null;
  }

  static String? _accountText(dynamic node) {
    if (node == null) return null;
    if (node is String) return node.isEmpty ? null : node;
    if (node is! Map) return null;
    final simple = node['simpleText'];
    if (simple is String && simple.isNotEmpty) return simple;
    final runs = node['runs'];
    if (runs is List) {
      final text = runs
          .map((r) => r is Map ? r['text'] : null)
          .whereType<String>()
          .join();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  @override
  String toString() =>
      'AccountInfo(name: $name, email: $email, channelHandle: $channelHandle)';
}

/// Filter chip on a YouTube Music Library page (`FEmusic_library_landing` / sibling feeds).
class LibraryFilterChip {
  final String title;
  final String browseId;
  final String? params;
  final bool isSelected;

  const LibraryFilterChip({
    required this.title,
    required this.browseId,
    this.params,
    this.isSelected = false,
  });

  factory LibraryFilterChip.fromMap(Map<String, dynamic> map) {
    return LibraryFilterChip(
      title: map['title'] as String? ?? '',
      browseId: map['browseId'] as String? ?? '',
      params: map['params'] as String?,
      isSelected: map['isSelected'] as bool? ?? false,
    );
  }
}

/// Sort option on a YouTube Music Library page (`musicSortFilterButtonRenderer`).
class LibrarySortOption {
  final String title;
  final String continuation;
  final bool isSelected;

  const LibrarySortOption({
    required this.title,
    required this.continuation,
    this.isSelected = false,
  });

  factory LibrarySortOption.fromMap(Map<String, dynamic> map) {
    return LibrarySortOption(
      title: map['title'] as String? ?? '',
      continuation: map['continuation'] as String? ?? '',
      isSelected: map['isSelected'] as bool? ?? false,
    );
  }
}

/// Parsed page from a YouTube Music Library browse or continuation request.
class LibraryPageResult {
  /// Parsed catalog items (`PlaylistDetailed`, `AlbumDetailed`, `ArtistDetailed`,
  /// `SongDetailed`, `VideoDetailed`, `PodcastDetailed`, `EpisodeDetailed`).
  final List<Object> items;
  final List<LibraryFilterChip> chips;
  final List<LibrarySortOption> sortOptions;
  final String? continuation;

  const LibraryPageResult({
    required this.items,
    this.chips = const [],
    this.sortOptions = const [],
    this.continuation,
  });

  factory LibraryPageResult.fromMap(Map<String, dynamic> map) {
    return LibraryPageResult(
      items: List<Object>.from(map['items'] as List? ?? const []),
      chips: (map['chips'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => LibraryFilterChip.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      sortOptions: (map['sortOptions'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => LibrarySortOption.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      continuation: map['continuation'] as String?,
    );
  }
}

/// One of the signed-in viewer's own playlists returned by `playlist/get_add_to_playlist`.
class PlaylistAddTarget {
  final String playlistId;
  final String title;

  /// `PUBLIC`, `UNLISTED`, `PRIVATE`, or `null` when omitted.
  final String? privacy;

  /// Whether this playlist already holds the queried video.
  final bool containsVideo;

  const PlaylistAddTarget({
    required this.playlistId,
    required this.title,
    this.privacy,
    this.containsVideo = false,
  });

  factory PlaylistAddTarget.fromMap(Map<String, dynamic> map) {
    return PlaylistAddTarget(
      playlistId: map['playlistId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      privacy: map['privacy'] as String?,
      containsVideo: map['containsVideo'] as bool? ?? false,
    );
  }
}

/// One labelled section of YouTube Music song credits (e.g. `Written by`,
/// `Produced by`, `Music metadata provided by`). Titles are localized by
/// YouTube Music according to the session `hl`.
class SongCreditSection {
  final String title;
  final List<String> entries;

  const SongCreditSection({required this.title, required this.entries});

  factory SongCreditSection.fromMap(Map<String, dynamic> map) {
    return SongCreditSection(
      title: (map['title'] as String?) ?? '',
      entries: (map['entries'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {'title': title, 'entries': entries};
}

/// Track credits returned by YouTube Music's `MUSIC_PAGE_TYPE_TRACK_CREDITS`
/// (`MPTC<videoId>`) dialog.
class SongCredits with HasArtists {
  final String videoId;
  final String title;
  final String? dialogTitle;
  @override
  final List<ArtistBasic> artists;
  final List<ThumbnailFull> thumbnails;
  final int? year;
  final String? musicVideoType;
  final String? description;
  final List<SongCreditSection> sections;

  SongCredits({
    required this.videoId,
    required this.title,
    this.dialogTitle,
    required this.artists,
    this.thumbnails = const [],
    this.year,
    this.musicVideoType,
    this.description,
    this.sections = const [],
  });

  /// Whether YouTube Music returned at least one credit section.
  bool get hasCredits => sections.isNotEmpty;

  factory SongCredits.fromMap(Map<String, dynamic> map) {
    return SongCredits(
      videoId: (map['videoId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      dialogTitle: map['dialogTitle'] as String?,
      artists: artistsFromMap(map),
      thumbnails: (map['thumbnails'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => ThumbnailFull.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      year: map['year'] as int?,
      musicVideoType: map['musicVideoType'] as String?,
      description: map['description'] as String?,
      sections: (map['sections'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => SongCreditSection.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {
    'videoId': videoId,
    'title': title,
    if (dialogTitle != null) 'dialogTitle': dialogTitle,
    'artists': artists
        .map((a) => {'artistId': a.artistId, 'name': a.name})
        .toList(),
    'thumbnails': thumbnails
        .map((t) => {'url': t.url, 'width': t.width, 'height': t.height})
        .toList(),
    if (year != null) 'year': year,
    if (musicVideoType != null) 'musicVideoType': musicVideoType,
    if (description != null) 'description': description,
    'sections': sections.map((s) => s.toMap()).toList(),
  };
}

/// Combined text queries and rich catalog items returned by
/// `music/get_search_suggestions`.
class SearchSuggestionsResult {
  final List<String> queries;
  final List<SearchResult> items;

  const SearchSuggestionsResult({
    this.queries = const [],
    this.items = const [],
  });

  bool get hasItems => items.isNotEmpty;
}

/// Hero top result card (`musicCardShelfRenderer`) from a general search.
class SearchTopResult {
  /// Primary catalog entity shown in the card (artist, album, playlist, song…).
  final SearchResult result;

  /// Raw card subtitle, e.g. `Artist • 75.3M monthly audience`.
  final String? subtitle;

  /// Child rows shown inside the card (e.g. an artist's top songs).
  final List<SearchResult> items;

  const SearchTopResult({
    required this.result,
    this.subtitle,
    this.items = const [],
  });
}

/// General search results with an optional hero top result and regular rows.
class SearchResults {
  final SearchTopResult? topResult;
  final List<SearchResult> results;

  const SearchResults({this.topResult, this.results = const []});

  bool get hasTopResult => topResult != null;
}
