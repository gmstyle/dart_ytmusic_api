enum PageType {
  musicPageTypeAlbum,
  musicPageTypePlaylist,
  musicVideoTypeOmv;

  static String string(PageType pageType) {
    switch (pageType) {
      case PageType.musicPageTypeAlbum:
        return 'MUSIC_PAGE_TYPE_ALBUM';
      case PageType.musicPageTypePlaylist:
        return 'MUSIC_PAGE_TYPE_PLAYLIST';
      case PageType.musicVideoTypeOmv:
        return 'MUSIC_VIDEO_TYPE_OMV';
    }
  }
}

const String feMusicHome = "FEmusic_home";
const String feMusicExplore = "FEmusic_explore";
const String feMusicCharts = "FEmusic_charts";
const String feMusicMoodsAndGenres = "FEmusic_moods_and_genres";
const String feMusicMoodsAndGenresCategory =
    "FEmusic_moods_and_genres_category";
const String feMusicNewReleases = "FEmusic_new_releases";
const String feMusicLibraryLanding = "FEmusic_library_landing";
const String feMusicLikedPlaylists = "FEmusic_liked_playlists";
const String feMusicLikedVideos = "FEmusic_liked_videos";
const String feMusicLikedAlbums = "FEmusic_liked_albums";
const String feMusicLibraryArtists = "FEmusic_library_corpus_track_artists";
const String feMusicLibrarySubscriptions = "FEmusic_library_corpus_artists";
const String feMusicLibraryPodcasts = "FEmusic_library_non_music_audio_list";
const String feMusicHistory = "FEmusic_history";

/// Rating status for YouTube Music songs and playlists/albums.
enum LikeStatus { like, dislike, indifferent }

/// Visibility for YouTube Music playlists.
enum PlaylistPrivacy {
  public('PUBLIC'),
  unlisted('UNLISTED'),
  private('PRIVATE');

  const PlaylistPrivacy(this.wireValue);
  final String wireValue;

  /// Parses an Innertube playlist privacy string (`PUBLIC`, `UNLISTED`, `PRIVATE`).
  static PlaylistPrivacy? fromWireValue(String? value) {
    if (value == null) return null;
    final normalized = value.trim().toUpperCase();
    for (final privacy in PlaylistPrivacy.values) {
      if (privacy.wireValue == normalized) return privacy;
    }
    return null;
  }
}

const String androidClientName = 'ANDROID_MUSIC';
const String androidClientVersion = '8.05.50';

/// Innertube `search` params (protobuf) for typed catalogue searches.
const String searchParamsSongs = 'Eg-KAQwIARAAGAAgACgAMABqChAEEAMQCRAFEAo%3D';
const String searchParamsVideos = 'Eg-KAQwIABABGAAgACgAMABqChAEEAMQCRAFEAo%3D';
const String searchParamsArtists = 'Eg-KAQwIABAAGAAgASgAMABqChAEEAMQCRAFEAo%3D';
const String searchParamsAlbums = 'Eg-KAQwIABAAGAEgACgAMABqChAEEAMQCRAFEAo%3D';
const String searchParamsPlaylists =
    'Eg-KAQwIABAAGAAgACgBMABqChAEEAMQCRAFEAo%3D';
const String searchParamsCommunityPlaylists =
    'EgeKAQQoAEABagwQDhAKEAMQBBAJEAU%3D';
const String searchParamsFeaturedPlaylists =
    'EgeKAQQoADgBagwQDhAKEAMQBBAJEAU%3D';
const String searchParamsPodcasts = 'EgWKAQJQAWoMEA4QChADEAQQCRAF';
const String searchParamsEpisodes = 'EgWKAQJIAWoMEA4QChADEAQQCRAF';
const String searchParamsProfiles = 'EgWKAQJYAWoMEA4QChADEAQQCRAF';

/// Browse ID prefix for YouTube Music track credits dialogs
/// (`MUSIC_PAGE_TYPE_TRACK_CREDITS`).
const String trackCreditsBrowsePrefix = 'MPTC';
