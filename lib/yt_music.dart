import 'dart:convert';
import 'dart:isolate';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dart_ytmusic_api/enums.dart';
import 'package:dart_ytmusic_api/parsers/album_parser.dart';
import 'package:dart_ytmusic_api/parsers/artist_parser.dart';
import 'package:dart_ytmusic_api/parsers/credits_parser.dart';
import 'package:dart_ytmusic_api/parsers/explore_parser.dart';
import 'package:dart_ytmusic_api/parsers/library_parser.dart';
import 'package:dart_ytmusic_api/parsers/parser.dart';
import 'package:dart_ytmusic_api/parsers/playlist_parser.dart';
import 'package:dart_ytmusic_api/parsers/podcast_parser.dart';
import 'package:dart_ytmusic_api/parsers/related_parser.dart';
import 'package:dart_ytmusic_api/parsers/search_parser.dart';
import 'package:dart_ytmusic_api/parsers/song_parser.dart';
import 'package:dart_ytmusic_api/parsers/user_parser.dart';
import 'package:dart_ytmusic_api/parsers/video_parser.dart';
import 'package:dart_ytmusic_api/parsers/watch_parser.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/utils/artists.dart';
import 'package:dart_ytmusic_api/utils/filters.dart';
import 'package:dart_ytmusic_api/utils/continuation_token.dart';
import 'package:dart_ytmusic_api/utils/playable_video_id.dart';
import 'package:dart_ytmusic_api/utils/auth_cookies.dart';
import 'package:dart_ytmusic_api/utils/sapisid.dart';
import 'package:dart_ytmusic_api/utils/traverse.dart';
import 'package:http/http.dart' as http;

class YTMusic {
  static final YTMusic _instance = YTMusic._internal();

  factory YTMusic() {
    return _instance;
  }

  /// Creates an isolated [YTMusic] instance (e.g. for unit tests).
  factory YTMusic.withClient({http.Client? httpClient, CookieJar? cookieJar}) {
    return YTMusic._internal(httpClient: httpClient, cookieJar: cookieJar);
  }

  YTMusic._internal({http.Client? httpClient, CookieJar? cookieJar}) {
    this.cookieJar = cookieJar ?? CookieJar();
    config = {};
    _client = httpClient ?? http.Client();
    _baseHeaders = {
      "User-Agent":
          "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/148.0.0.0 Safari/537.36",
      "Accept":
          "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8",
      "Accept-Language": "en-US,en;q=0.9",
      "sec-ch-ua":
          '"Chromium";v="148", "Google Chrome";v="148", "Not/A)Brand";v="99"',
      "sec-ch-ua-mobile": "?0",
      "sec-ch-ua-platform": '"Linux"',
    };
  }

  late CookieJar cookieJar;
  late Map<String, String> config;
  late http.Client _client;
  late Map<String, String> _baseHeaders;
  bool hasInitialized = false;
  bool _hasLiveConfig = false;
  String? _overrideGl;
  String? _overrideHl;
  Future<void>? _configRefreshInFlight;
  String? ytMusicHomeRawHtml;

  /// Invoked when a response rotates persistent session cookies (`Set-Cookie`).
  void Function()? onSessionCookiesChanged;

  /// Invoked when a response explicitly wipes `LOGIN_INFO` (remote logout).
  Future<void> Function()? onSessionRevoked;

  /// Initializes the YTMusic instance with provided cookies, geolocation, and language.
  Future<YTMusic> initialize({
    String? cookies,
    String? gl,
    String? hl,
    String? ytMusicHomeRawHtml,
  }) async {
    if (gl != null) _overrideGl = gl;
    if (hl != null) _overrideHl = hl;
    if (ytMusicHomeRawHtml != null) {
      this.ytMusicHomeRawHtml = ytMusicHomeRawHtml;
    }

    if (hasInitialized && _hasLiveConfig) {
      return this;
    }

    if (cookies != null) {
      await applyAuthCookies(cookieJar, parseCookieHeader(cookies));
    }

    // Fetch configuration from YouTube Music homepage (or provided HTML)
    await fetchConfig();

    // Override GL/HL if user supplied them explicitly
    if (_overrideGl != null) {
      config['GL'] = _overrideGl!;
    }
    if (_overrideHl != null) {
      config['HL'] = _overrideHl!;
    }

    hasInitialized = true;

    return this;
  }

  /// Fetches the configuration data required for API requests (single-flight).
  Future<void> fetchConfig() {
    final inFlight = _configRefreshInFlight;
    if (inFlight != null) return inFlight;
    final future = _fetchConfigImpl().whenComplete(() {
      _configRefreshInFlight = null;
    });
    _configRefreshInFlight = future;
    return future;
  }

  Future<void> _fetchConfigImpl() async {
    // Hardcoded fallbacks — stable values that rarely/never change.
    // INNERTUBE_CLIENT_VERSION is the only one that drifts; we try to extract
    // it from the homepage HTML below and fall back to this known-good value.
    final nextConfig = <String, String>{
      'INNERTUBE_API_VERSION': 'v1',
      'INNERTUBE_CLIENT_NAME': 'WEB_REMIX',
      'INNERTUBE_CONTEXT_CLIENT_NAME': '67',
      'INNERTUBE_CLIENT_VERSION': '1.20261213.16.00',
      'INNERTUBE_API_KEY': '',
      'VISITOR_DATA': '',
      'USER_SESSION_ID': '',
      'SESSION_INDEX': '',
      'DELEGATED_SESSION_ID': '',
      'DATASYNC_ID': '',
      'LOGGED_IN': '',
      'STS': '',
      'GL': 'US',
      'HL': 'en',
      'DEVICE': '',
      'PAGE_CL': '',
      'PAGE_BUILD_LABEL': '',
    };

    var html = ytMusicHomeRawHtml;
    var liveHtmlFetched = false;
    final uri = Uri.parse('https://music.youtube.com/');
    if (html == null) {
      final first = await _fetchMusicHomepage(uri);
      if (first == null) {
        if (_overrideGl != null) nextConfig['GL'] = _overrideGl!;
        if (_overrideHl != null) nextConfig['HL'] = _overrideHl!;
        config
          ..clear()
          ..addAll(nextConfig);
        _hasLiveConfig = false;
        return;
      }
      html = first;
      liveHtmlFetched = true;

      // Auth cookies often need one homepage hit to rotate SID/LOGIN_INFO
      // before ytcfg reports LOGGED_IN / USER_SESSION_ID.
      _applyYtcfgFromHtml(html, target: nextConfig);
      final signedIn = await isSignedIn(cookieJar);
      final sessionId = nextConfig['USER_SESSION_ID'] ?? '';
      if (signedIn && sessionId.isEmpty) {
        final second = await _fetchMusicHomepage(uri);
        if (second != null) {
          html = second;
        }
      }
    }

    if (html.contains('not optimized for your browser')) {
      print(
        'Warning: YouTube Music returned a compatibility warning page — using hardcoded fallback config',
      );
      if (_overrideGl != null) nextConfig['GL'] = _overrideGl!;
      if (_overrideHl != null) nextConfig['HL'] = _overrideHl!;
      config
        ..clear()
        ..addAll(nextConfig);
      _hasLiveConfig = false;
      return; // fallbacks already set above
    }

    _applyYtcfgFromHtml(html, target: nextConfig);
    if (_overrideGl != null) nextConfig['GL'] = _overrideGl!;
    if (_overrideHl != null) nextConfig['HL'] = _overrideHl!;
    config
      ..clear()
      ..addAll(nextConfig);
    _hasLiveConfig =
        ytMusicHomeRawHtml != null ||
        (liveHtmlFetched && (config['VISITOR_DATA'] ?? '').isNotEmpty);
  }

  Future<Map<String, String>> _loadCookiesForRequest(
    Uri uri, {
    bool forceSocs = false,
  }) async {
    final map = cleanCookieMap(await cookieJar.loadForRequest(uri));
    if (forceSocs) {
      map['SOCS'] = kYtSocsConsentValue;
    }
    return map;
  }

  Future<void> _handleSessionRevoked() async {
    for (final key in const [
      'USER_SESSION_ID',
      'SESSION_INDEX',
      'DELEGATED_SESSION_ID',
      'DATASYNC_ID',
      'LOGGED_IN',
    ]) {
      config[key] = '';
    }
    if (onSessionRevoked != null) {
      await onSessionRevoked!();
    }
  }

  Future<String?> _fetchMusicHomepage(Uri uri) async {
    // SOCS=CAI bypasses Google's cookie-consent gate. Overwriting any other
    // SOCS from the jar prevents Music returning the stub page.
    final cookieMap = await _loadCookiesForRequest(uri, forceSocs: true);
    final headers = {
      ..._baseHeaders,
      'upgrade-insecure-requests': '1',
      'sec-fetch-dest': 'document',
      'sec-fetch-mode': 'navigate',
      'sec-fetch-site': 'none',
      'sec-fetch-user': '?1',
      'cookie': formatCookieHeader(cookieMap),
    };
    try {
      final response = await _client.get(uri, headers: headers);
      await saveSetCookiesFromResponse(
        cookieJar,
        uri,
        response,
        onSessionCookiesChanged: onSessionCookiesChanged,
        onLoginInfoWiped: _handleSessionRevoked,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      return response.body;
    } catch (e) {
      print('Warning: failed to fetch YouTube Music homepage: $e');
      return null;
    }
  }

  void _applyYtcfgFromHtml(String html, {Map<String, String>? target}) {
    final dest = target ?? config;
    final ytcfg = _parseAllYtcfgBlocks(html);
    for (final key in const [
      'VISITOR_DATA',
      'INNERTUBE_CONTEXT_CLIENT_NAME',
      'INNERTUBE_CLIENT_VERSION',
      'DEVICE',
      'PAGE_CL',
      'PAGE_BUILD_LABEL',
      'INNERTUBE_API_KEY',
      'INNERTUBE_API_VERSION',
      'INNERTUBE_CLIENT_NAME',
      'GL',
      'HL',
      'USER_SESSION_ID',
      'SESSION_INDEX',
      'DELEGATED_SESSION_ID',
      'DATASYNC_ID',
      'LOGGED_IN',
      'STS',
    ]) {
      final v = ytcfg[key];
      if (v != null) dest[key] = v.toString();
    }
    if ((dest['SESSION_INDEX'] ?? '').isEmpty &&
        ytcfg['sessionIndex'] != null) {
      dest['SESSION_INDEX'] = ytcfg['sessionIndex'].toString();
    }
    if ((dest['DELEGATED_SESSION_ID'] ?? '').isEmpty &&
        ytcfg['delegatedSessionId'] != null) {
      dest['DELEGATED_SESSION_ID'] = ytcfg['delegatedSessionId'].toString();
    }
    if ((dest['STS'] ?? '').isEmpty && ytcfg['signatureTimestamp'] != null) {
      dest['STS'] = ytcfg['signatureTimestamp'].toString();
    }
  }

  /// Parses all `ytcfg.set({...})` blocks in [html] and merges their entries.
  /// Blocks that are not valid JSON (e.g. single-quoted JS objects) are skipped.
  Map<String, dynamic> _parseAllYtcfgBlocks(String html) {
    final result = <String, dynamic>{};
    const marker = 'ytcfg.set(';
    var pos = 0;
    while (true) {
      final idx = html.indexOf(marker, pos);
      if (idx == -1) break;
      var start = idx + marker.length;
      while (start < html.length &&
          (html[start] == ' ' ||
              html[start] == '\t' ||
              html[start] == '\n' ||
              html[start] == '\r')) {
        start++;
      }
      if (start >= html.length || html[start] != '{') {
        pos = idx + 1;
        continue;
      }
      var depth = 0;
      var inString = false;
      var escaped = false;
      int? end;
      for (var i = start; i < html.length; i++) {
        final c = html[i];
        if (escaped) {
          escaped = false;
          continue;
        }
        if (c == '\\' && inString) {
          escaped = true;
          continue;
        }
        if (c == '"') {
          inString = !inString;
          continue;
        }
        if (inString) continue;
        if (c == '{') {
          depth++;
        } else if (c == '}' && --depth == 0) {
          end = i;
          break;
        }
      }
      if (end != null) {
        try {
          final block = json.decode(html.substring(start, end + 1));
          if (block is Map<String, dynamic>) result.addAll(block);
        } catch (_) {}
      }
      pos = (end ?? idx) + 1;
    }
    return result;
  }

  /// Constructs and performs an API request to the specified endpoint with optional body and query parameters.
  Future<dynamic> constructRequest(
    String endpoint, {
    Map<String, dynamic> body = const {},
    Map<String, String> query = const {},
    ClientRequestOptions? options,
  }) => _constructRequestInternal(
    endpoint,
    body: body,
    query: query,
    options: options,
    allowRetryOn403: true,
  );

  Future<dynamic> _constructRequestInternal(
    String endpoint, {
    Map<String, dynamic> body = const {},
    Map<String, String> query = const {},
    ClientRequestOptions? options,
    required bool allowRetryOn403,
  }) async {
    if (hasInitialized && !_hasLiveConfig && ytMusicHomeRawHtml == null) {
      await fetchConfig();
    }

    final baseUrl = "https://music.youtube.com/";
    final fullQuery = {...query, "prettyPrint": "false"};
    final apiKey = config['INNERTUBE_API_KEY'];
    if (apiKey != null && apiKey.isNotEmpty) {
      fullQuery["key"] = apiKey;
    }

    final apiVersion = config['INNERTUBE_API_VERSION'] ?? 'v1';
    final uri = Uri.parse(baseUrl).replace(
      path: "youtubei/$apiVersion/$endpoint",
      queryParameters: fullQuery,
    );

    final overrideClient = options?.clientName;
    final isWebRemix = overrideClient == null || overrideClient == 'WEB_REMIX';
    final isAndroidMusic = overrideClient == 'ANDROID_MUSIC';

    final headerClientName = isWebRemix
        ? (config['INNERTUBE_CONTEXT_CLIENT_NAME'] ?? '67')
        : (isAndroidMusic ? '21' : overrideClient);
    final headerClientVersion =
        options?.clientVersion ??
        (isWebRemix ? (config['INNERTUBE_CLIENT_VERSION'] ?? '') : '');
    final bodyClientName =
        overrideClient ?? config['INNERTUBE_CLIENT_NAME'] ?? 'WEB_REMIX';
    final bodyClientVersion =
        options?.clientVersion ?? config['INNERTUBE_CLIENT_VERSION'];

    final visitorData = config['VISITOR_DATA'] ?? '';
    final device = config['DEVICE'] ?? '';
    final pageCl = config['PAGE_CL'] ?? '';
    final pageLabel = config['PAGE_BUILD_LABEL'] ?? '';
    final utcOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;

    final headers = <String, String>{
      if (!isAndroidMusic)
        ..._baseHeaders
      else ...{
        "User-Agent":
            "com.google.android.apps.youtube.music/${headerClientVersion.isNotEmpty ? headerClientVersion : androidClientVersion} (Linux; U; Android 13) gzip",
        "Accept-Language": "en-US,en;q=0.9",
      },
      "accept": "*/*",
      "content-type": "application/json",
      if (isWebRemix) ...{
        "origin": "https://music.youtube.com",
        "referer": "https://music.youtube.com/",
        "x-origin": "https://music.youtube.com",
        "sec-fetch-dest": "empty",
        "sec-fetch-mode": "same-origin",
        "sec-fetch-site": "same-origin",
      },
      if (visitorData.isNotEmpty) "X-Goog-Visitor-Id": visitorData,
      if (headerClientName.isNotEmpty)
        "X-YouTube-Client-Name": headerClientName,
      if (headerClientVersion.isNotEmpty)
        "X-YouTube-Client-Version": headerClientVersion,
      if (device.isNotEmpty) "X-YouTube-Device": device,
      if (isWebRemix && pageCl.isNotEmpty) "X-YouTube-Page-CL": pageCl,
      if (isWebRemix && pageLabel.isNotEmpty) "X-YouTube-Page-Label": pageLabel,
      "X-YouTube-Utc-Offset": utcOffsetMinutes.toString(),
    };

    var hasAuthorization = false;
    if (!isAndroidMusic) {
      final cookieMap = await _loadCookiesForRequest(uri);
      final cookieString = formatCookieHeader(cookieMap);
      if (cookieString.isNotEmpty) {
        headers['cookie'] = cookieString;
      }

      final auth = authorizationHeader(
        cookieMap,
        'https://music.youtube.com',
        userSessionId: config['USER_SESSION_ID'],
      );
      if (auth != null) {
        hasAuthorization = true;
        headers['Authorization'] = auth;
        headers['X-Youtube-Bootstrap-Logged-In'] = 'true';
        final sessionIndex = config['SESSION_INDEX'];
        headers['X-Goog-AuthUser'] =
            (sessionIndex != null && sessionIndex.isNotEmpty)
            ? sessionIndex
            : '0';
        final delegatedId = config['DELEGATED_SESSION_ID'];
        if (delegatedId != null && delegatedId.isNotEmpty) {
          headers['X-Goog-PageId'] = delegatedId;
        }
      }
    }

    final dataSyncId = config['DATASYNC_ID'] ?? '';
    final onBehalfOfUser = dataSyncId.isNotEmpty
        ? dataSyncId.split('||').first.trim()
        : '';

    final requestBody = {
      "context": {
        "capabilities": {},
        "client": {
          "clientName": bodyClientName,
          "clientVersion": bodyClientVersion,
          "experimentIds": [],
          "experimentsToken": "",
          "gl": config['GL'],
          "hl": config['HL'],
          if (visitorData.isNotEmpty) "visitorData": visitorData,
          "locationInfo": {
            "locationPermissionAuthorizationStatus":
                "LOCATION_PERMISSION_AUTHORIZATION_STATUS_UNSUPPORTED",
          },
          "musicAppInfo": {
            "musicActivityMasterSwitch":
                "MUSIC_ACTIVITY_MASTER_SWITCH_INDETERMINATE",
            "musicLocationMasterSwitch":
                "MUSIC_LOCATION_MASTER_SWITCH_INDETERMINATE",
            "pwaInstallabilityStatus": "PWA_INSTALLABILITY_STATUS_UNKNOWN",
          },
          "utcOffsetMinutes": utcOffsetMinutes,
        },
        "request": {
          "useSsl": true,
          "internalExperimentFlags": [
            {
              "key": "force_music_enable_outertube_tastebuilder_browse",
              "value": "true",
            },
            {
              "key": "force_music_enable_outertube_playlist_detail_browse",
              "value": "true",
            },
            {
              "key": "force_music_enable_outertube_search_suggestions",
              "value": "true",
            },
          ],
          "sessionIndex": {},
        },
        "user": {
          "enableSafetyMode": false,
          if (hasAuthorization && onBehalfOfUser.isNotEmpty)
            "onBehalfOfUser": onBehalfOfUser,
        },
      },
      ...body,
    };

    try {
      final response = await _client.post(
        uri,
        headers: headers,
        body: json.encode(requestBody),
      );

      // Absorb rotated cookies; usableSetCookies ignores Max-Age<=0 / empty wipes.
      await saveSetCookiesFromResponse(
        cookieJar,
        uri,
        response,
        onSessionCookiesChanged: onSessionCookiesChanged,
        onLoginInfoWiped: _handleSessionRevoked,
      );

      if (response.statusCode == 403 &&
          allowRetryOn403 &&
          ytMusicHomeRawHtml == null) {
        await fetchConfig();
        return await _constructRequestInternal(
          endpoint,
          body: body,
          query: query,
          options: options,
          allowRetryOn403: false,
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Decode JSON in a separate isolate to avoid blocking the main thread
        // on large responses (e.g. playlists with hundreds of tracks).
        final jsonData = await Isolate.run(() => json.decode(response.body));
        return jsonData;
      } else {
        throw Exception(
          'Failed to make request to $uri - ${response.statusCode} - [${response.body}]',
        );
      }
    } on http.ClientException catch (e) {
      print('HTTP Client Exception during request to $uri: $e');
      rethrow;
    } catch (e) {
      print('Error during request to $uri: $e');
      rethrow;
    }
  }

  /// Signed-in account card from `account/account_menu`, or `null` when guest.
  Future<AccountInfo?> getAccountInfo() async {
    final response = await constructRequest('account/account_menu');
    return AccountInfo.fromAccountMenu(response);
  }

  /// Retrieves search suggestions for a given query.
  Future<List<String>> getSearchSuggestions(String query) async {
    final response = await constructRequest(
      "music/get_search_suggestions",
      body: {"input": query},
    );

    return traverseList(response, ["query"]).whereType<String>().toList();
  }

  /// Retrieves both text queries and rich catalog items (artists, songs,
  /// videos, albums, playlists) from `music/get_search_suggestions`.
  Future<SearchSuggestionsResult> getRichSearchSuggestions(String query) async {
    final response = await constructRequest(
      "music/get_search_suggestions",
      body: {"input": query},
    );

    return SearchParser.parseSuggestions(response);
  }

  /// Performs a search for music with the given query and returns a list of search results.
  ///
  /// [limit] caps how many parsed items to return from the first page
  /// (generic search is not paginated by YouTube Music).
  Future<List<SearchResult>> search(String query, {int limit = 20}) async {
    final items = await _searchRaw(query, null, limit);
    return items
        .map(SearchParser.parse)
        .whereType<SearchResult>()
        .take(limit)
        .toList();
  }

  /// Performs a general search and returns the optional hero top result card
  /// (`musicCardShelfRenderer`) together with the regular result rows.
  ///
  /// [limit] caps how many regular [SearchResults.results] are returned; the
  /// top result card is returned separately in [SearchResults.topResult].
  Future<SearchResults> searchWithTopResult(
    String query, {
    int limit = 20,
  }) async {
    final searchData = await constructRequest('search', body: {'query': query});
    return SearchParser.parseSearchResults(searchData, limit: limit);
  }

  /// Performs a search specifically for songs with the given query and returns a list of song details.
  Future<List<SongDetailed>> searchSongs(String query, {int limit = 20}) async {
    final items = await _searchRaw(query, searchParamsSongs, limit);
    return items.map(SongParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search specifically for videos with the given query and returns a list of video details.
  Future<List<VideoDetailed>> searchVideos(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsVideos, limit);
    return items.map(VideoParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search specifically for artists with the given query and returns a list of artist details.
  Future<List<ArtistDetailed>> searchArtists(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsArtists, limit);
    return items.map(ArtistParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search specifically for albums with the given query and returns a list of album details.
  Future<List<AlbumDetailed>> searchAlbums(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsAlbums, limit);
    return items.map(AlbumParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search specifically for playlists with the given query and returns a list of playlist details.
  Future<List<PlaylistDetailed>> searchPlaylists(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsPlaylists, limit);
    return items.map(PlaylistParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search for Community playlists with the given query.
  Future<List<PlaylistDetailed>> searchCommunityPlaylists(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(
      query,
      searchParamsCommunityPlaylists,
      limit,
    );
    return items.map(PlaylistParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search for Featured playlists with the given query.
  Future<List<PlaylistDetailed>> searchFeaturedPlaylists(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsFeaturedPlaylists, limit);
    return items.map(PlaylistParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search specifically for podcasts.
  Future<List<PodcastDetailed>> searchPodcasts(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsPodcasts, limit);
    return items.map(PodcastParser.parseSearchResult).take(limit).toList();
  }

  /// Performs a search specifically for podcast episodes.
  Future<List<EpisodeDetailed>> searchEpisodes(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsEpisodes, limit);
    return items
        .map(PodcastParser.parseEpisodeSearchResult)
        .take(limit)
        .toList();
  }

  /// Performs a search specifically for user profiles.
  Future<List<ProfileDetailed>> searchProfiles(
    String query, {
    int limit = 20,
  }) async {
    final items = await _searchRaw(query, searchParamsProfiles, limit);
    return items
        .map(PodcastParser.parseProfileSearchResult)
        .take(limit)
        .toList();
  }

  Future<List<dynamic>> _searchRaw(
    String query,
    String? params,
    int limit,
  ) async {
    final body = <String, dynamic>{'query': query};
    if (params != null) {
      body['params'] = params;
    }
    final searchData = await constructRequest('search', body: body);
    final items = List<dynamic>.from(
      traverseList(searchData, ['musicResponsiveListItemRenderer']),
    );
    if (params == null || items.length >= limit) {
      return items.take(limit).toList();
    }

    dynamic continuation = traverse(searchData, ['continuation']);
    if (continuation is List && continuation.isNotEmpty) {
      continuation = continuation[0];
    }
    while (continuation is String &&
        continuation.isNotEmpty &&
        items.length < limit) {
      final more = await constructRequest(
        'search',
        query: {'continuation': continuation},
      );
      items.addAll(traverseList(more, ['musicResponsiveListItemRenderer']));
      final next = traverse(more, ['continuation']);
      if (next is String) {
        continuation = next;
      } else if (next is List && next.isNotEmpty) {
        continuation = next[0];
      } else {
        break;
      }
    }
    return items.take(limit).toList();
  }

  /// Retrieves detailed information about a song given its video ID.
  Future<SongFull> getSong(String videoId) async {
    if (!RegExp(r"^[a-zA-Z0-9-_]{11}$").hasMatch(videoId)) {
      throw Exception("Invalid videoId");
    }

    final data = await constructRequest(
      "player",
      body: {"videoId": videoId, "contentCheckOk": true, "racyCheckOk": true},
    );
    final nextInfo = await _getCurrentTrackInfoFromNext(videoId);
    final song = SongParser.parse(
      data,
      album: nextInfo.album,
      isExplicit: nextInfo.isExplicit,
      artists: nextInfo.artists,
      likeStatus: nextInfo.likeStatus,
      musicVideoType: nextInfo.musicVideoType,
    );
    if (song.videoId != videoId) {
      throw Exception("Invalid videoId");
    }
    return song;
  }

  /// Calls the `/next` endpoint to extract album info, credited artists,
  /// the "Explicit" badge, and the viewer's like status for the current song.
  ///
  /// The `/player` endpoint used by [getSong] does not expose the explicit
  /// content badge, collaboration credits, or like status, so they are resolved
  /// here using the same `/next` (watch queue) call already made to resolve
  /// the album, avoiding an extra network request.
  Future<
    ({
      AlbumBasic? album,
      bool isExplicit,
      List<ArtistBasic> artists,
      LikeStatus? likeStatus,
      String? musicVideoType,
    })
  >
  _getCurrentTrackInfoFromNext(String videoId) async {
    try {
      final nextData = await constructRequest(
        "next",
        body: {
          "videoId": videoId,
          "playlistId": "RDAMVM$videoId",
          "isAudioOnly": true,
        },
      );

      final playlistPanelRenderer =
          nextData?['contents']?['singleColumnMusicWatchNextResultsRenderer']?['tabbedRenderer']?['watchNextTabbedResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['musicQueueRenderer']?['content']?['playlistPanelRenderer'];

      final contents = playlistPanelRenderer?['contents'] as List<dynamic>?;
      final firstItem = contents != null && contents.isNotEmpty
          ? contents[0]
          : null;
      final current = firstItem is Map
          ? (firstItem['playlistPanelVideoRenderer'] ??
                firstItem['playlistPanelVideoWrapperRenderer']?['primaryRenderer']?['playlistPanelVideoRenderer'])
          : null;
      final likeStatus =
          parseLikeStatus(nextData?['playerOverlays'], videoId: videoId) ??
          parseLikeStatus(current, videoId: videoId) ??
          parseLikeStatus(nextData, videoId: videoId);

      if (contents == null || contents.isEmpty) {
        return (
          album: null,
          isExplicit: false,
          artists: const <ArtistBasic>[],
          likeStatus: likeStatus,
          musicVideoType: null,
        );
      }

      final isExplicit = hasExplicitBadge(current);
      final musicVideoType = parseMusicVideoType(current);
      final bylineRuns = current?['longBylineText']?['runs'] as List<dynamic>?;
      final longArtists = parseArtistRuns(bylineRuns);
      final artists = longArtists.isNotEmpty
          ? longArtists
          : parseArtistRuns(current?['shortBylineText']?['runs']);
      if (bylineRuns != null) {
        for (final run in bylineRuns) {
          final pageType =
              run?['navigationEndpoint']?['browseEndpoint']?['browseEndpointContextSupportedConfigs']?['browseEndpointContextMusicConfig']?['pageType']
                  as String?;
          if (pageType == 'MUSIC_PAGE_TYPE_ALBUM') {
            final albumName = run['text'] as String?;
            final albumId =
                run['navigationEndpoint']?['browseEndpoint']?['browseId']
                    as String?;
            if (albumName != null && albumId != null) {
              return (
                album: AlbumBasic(name: albumName, albumId: albumId),
                isExplicit: isExplicit,
                artists: artists,
                likeStatus: likeStatus,
                musicVideoType: musicVideoType,
              );
            }
          }
        }
      }

      // Fallback: use playlistId if it's an album ID (OLAK5uy_...)
      final playlistId = playlistPanelRenderer?['playlistId'] as String?;
      if (playlistId != null &&
          playlistId.startsWith('OLAK5uy_') &&
          contents.isNotEmpty) {
        final name =
            current?['longBylineText']?['runs']?.firstWhere(
                  (r) =>
                      r?['navigationEndpoint']?['browseEndpoint']?['browseEndpointContextSupportedConfigs']?['browseEndpointContextMusicConfig']?['pageType'] ==
                      'MUSIC_PAGE_TYPE_ALBUM',
                  orElse: () => null,
                )?['text']
                as String? ??
            current?['title']?['runs']?[0]?['text'] as String?;
        if (name != null) {
          return (
            album: AlbumBasic(name: name, albumId: playlistId),
            isExplicit: isExplicit,
            artists: artists,
            likeStatus: likeStatus,
            musicVideoType: musicVideoType,
          );
        }
      }

      return (
        album: null,
        isExplicit: isExplicit,
        artists: artists,
        likeStatus: likeStatus,
        musicVideoType: musicVideoType,
      );
    } catch (_) {
      return (
        album: null,
        isExplicit: false,
        artists: const <ArtistBasic>[],
        likeStatus: null,
        musicVideoType: null,
      );
    }
  }

  /// Retrieves a watch playlist (queue) for a video and/or playlist.
  ///
  /// Pass [params] (and optionally [playlistId]) from a [WatchQueueChip] to
  /// tune a radio/automix queue.
  Future<WatchPlaylistResult> getWatchPlaylist({
    String? videoId,
    String? playlistId,
    bool radio = false,
    bool shuffle = false,
    String? params,
  }) async {
    if (videoId == null && playlistId == null) {
      throw Exception('You must provide either a videoId or a playlistId');
    }

    if (videoId != null && !RegExp(r"^[a-zA-Z0-9-_]{11}$").hasMatch(videoId)) {
      throw Exception('Invalid videoId');
    }

    final body = <String, dynamic>{
      'enablePersistentPlaylistPanel': true,
      'isAudioOnly': true,
      'tunerSettingValue': 'AUTOMIX_SETTING_NORMAL',
    };

    if (videoId != null) {
      body['videoId'] = videoId;
    }

    var resolvedPlaylistId = playlistId;
    if (resolvedPlaylistId == null && videoId != null) {
      resolvedPlaylistId = 'RDAMVM$videoId';
    }
    if (resolvedPlaylistId != null) {
      body['playlistId'] = resolvedPlaylistId;
    }

    if (!radio && !shuffle) {
      body['watchEndpointMusicSupportedConfigs'] = {
        'watchEndpointMusicConfig': {
          'hasPersistentPlaylistPanel': true,
          'musicVideoType': 'MUSIC_VIDEO_TYPE_ATV',
        },
      };
    }
    if (shuffle && resolvedPlaylistId != null) {
      body['params'] = 'wAEB8gECKAE%3D';
    }
    if (radio) {
      body['params'] = 'wAEB';
    }
    if (params != null && params.isNotEmpty) {
      body['params'] = params;
    }

    final data = await constructRequest('next', body: body);
    final panel = WatchParser.playlistPanelContents(data);
    final contents = panel?['contents'] as List<dynamic>?;
    if (contents == null || contents.isEmpty) {
      throw Exception('Invalid response structure');
    }

    final tabBrowseIds = WatchParser.tabBrowseIds(data);
    return WatchPlaylistResult(
      tracks: WatchParser.parseWatchPlaylist(contents),
      playlistId:
          panel?['playlistId'] as String? ??
          WatchParser.playlistIdFromContents(contents),
      lyricsBrowseId: tabBrowseIds['MUSIC_PAGE_TYPE_TRACK_LYRICS'],
      relatedBrowseId: tabBrowseIds['MUSIC_PAGE_TYPE_TRACK_RELATED'],
      chips: WatchParser.parseQueueChips(data),
    );
  }

  /// Retrieves a list of up next songs for a given video ID.
  Future<List<UpNextsDetails>> getUpNexts(String videoId) async {
    final result = await getWatchPlaylist(videoId: videoId);
    return result.tracks.skip(1).map(_watchTrackToUpNext).toList();
  }

  UpNextsDetails _watchTrackToUpNext(WatchTrack track) {
    return UpNextsDetails(
      type: isMusicVideoType(track.musicVideoType) ? 'VIDEO' : 'SONG',
      videoId: track.videoId,
      title: track.title,
      artists: track.artists,
      album: track.album,
      duration: track.duration,
      thumbnails: track.thumbnails,
      isExplicit: track.isExplicit,
      musicVideoType: track.musicVideoType,
    );
  }

  /// Gets related content for a song from the Related tab browse id.
  Future<List<RelatedSection>> getSongRelated(String browseId) async {
    if (browseId.isEmpty) {
      throw Exception('Invalid browseId');
    }
    final data = await constructRequest('browse', body: {'browseId': browseId});
    return RelatedParser.parseSections(data);
  }

  /// Retrieves detailed information about a video given its video ID.
  Future<VideoFull> getVideo(String videoId) async {
    if (!RegExp(r"^[a-zA-Z0-9-_]{11}$").hasMatch(videoId)) {
      throw Exception("Invalid videoId");
    }

    final data = await constructRequest(
      "player",
      body: {"videoId": videoId, "contentCheckOk": true, "racyCheckOk": true},
    );
    final nextInfo = await _getCurrentTrackInfoFromNext(videoId);
    final video = VideoParser.parse(
      data,
      isExplicit: nextInfo.isExplicit,
      artists: nextInfo.artists,
      musicVideoType: nextInfo.musicVideoType,
    );
    if (video.videoId != videoId) {
      throw Exception("Invalid videoId");
    }
    return video;
  }

  /// Retrieves the lyrics of a song given its video ID.
  Future<String?> getLyrics(String videoId) async {
    if (!RegExp(r"^[a-zA-Z0-9-_]{11}$").hasMatch(videoId)) {
      throw Exception("Invalid videoId");
    }

    final data = await constructRequest("next", body: {"videoId": videoId});
    final browseId = traverse(traverseList(data, ["tabs", "tabRenderer"])[1], [
      "browseId",
    ]);

    final lyricsData = await constructRequest(
      "browse",
      body: {"browseId": browseId},
    );
    final lyrics = traverseString(lyricsData, [
      "description",
      "runs",
      "text",
    ])?.trim();

    return lyrics
        ?.replaceAll("\r", "")
        .split("\n")
        .where((element) => element.isNotEmpty)
        .join("\n");
  }

  Future<TimedLyricsRes?> getTimedLyrics(String videoId) async {
    if (!RegExp(r"^[a-zA-Z0-9-_]{11}$").hasMatch(videoId)) {
      throw Exception("Invalid videoId");
    }

    final data = await constructRequest("next", body: {"videoId": videoId});
    final browseId = traverse(traverseList(data, ["tabs", "tabRenderer"])[1], [
      "browseId",
    ]);

    final lyricsData = await constructRequest(
      "browse",
      body: {"browseId": browseId},
      options: ClientRequestOptions(
        clientName: androidClientName,
        clientVersion: androidClientVersion,
      ),
    );
    final timedLyrics = traverse(lyricsData, [
      'contents',
      'type',
      'lyricsData',
    ]);

    if (timedLyrics == null) {
      return null;
    }

    if (timedLyrics is List) {
      return null;
    }

    return TimedLyricsRes.fromMap(timedLyrics);
  }

  /// Retrieves song credits (`MUSIC_PAGE_TYPE_TRACK_CREDITS`) for [videoId].
  ///
  /// Accepts either a raw 11-character video id or an `MPTC`-prefixed browse id.
  /// Returns `null` when YouTube Music does not return a credits dialog.
  Future<SongCredits?> getSongCredits(String videoId) async {
    final cleanId = videoId.startsWith(trackCreditsBrowsePrefix)
        ? videoId.substring(trackCreditsBrowsePrefix.length)
        : videoId;
    _validateVideoId(cleanId);

    final data = await constructRequest(
      'browse',
      body: {'browseId': '$trackCreditsBrowsePrefix$cleanId'},
    );
    return CreditsParser.parse(data, cleanId);
  }

  /// Retrieves detailed information about an artist given its artist ID.
  Future<ArtistFull> getArtist(String artistId) async {
    final data = await constructRequest("browse", body: {"browseId": artistId});
    return ArtistParser.parse(data, artistId);
  }

  /// Retrieves a list of songs by a specific artist given the artist's ID.
  Future<List<SongDetailed>> getArtistSongs(String artistId) async {
    final artistData = await constructRequest(
      "browse",
      body: {"browseId": artistId},
    );
    final browseToken = traverse(artistData, [
      "musicShelfRenderer",
      "title",
      "browseId",
    ]);

    if (browseToken is List) {
      return [];
    }

    final songsData = await constructRequest(
      "browse",
      body: {"browseId": browseToken},
    );
    final continueToken = traverse(songsData, ["continuation"]);
    late final Map moreSongsData;

    if (continueToken is String) {
      moreSongsData = await constructRequest(
        "browse",
        query: {"continuation": continueToken},
      );
    } else {
      moreSongsData = {};
    }

    return [
          ...traverseList(songsData, ["musicResponsiveListItemRenderer"]),
          ...traverseList(moreSongsData, ["musicResponsiveListItemRenderer"]),
        ]
        .map(
          (s) => SongParser.parseArtistSong(
            s,
            ArtistBasic(
              artistId: artistId,
              name:
                  traverseString(artistData, ["header", "title", "text"]) ?? '',
            ),
          ),
        )
        .toList();
  }

  /// Retrieves a list of albums by a specific artist given the artist's ID.
  ///
  /// Follows discography grid continuations (up to 10 pages). When the artist
  /// page has no "Show all" browse endpoint, returns the carousel items.
  Future<List<AlbumDetailed>> getArtistAlbums(String artistId) {
    return _getArtistAlbumCatalog(artistId, ArtistParser.findAlbumsCarousel);
  }

  /// Retrieves a list of singles / EPs by a specific artist.
  ///
  /// Same pagination behaviour as [getArtistAlbums].
  Future<List<AlbumDetailed>> getArtistSingles(String artistId) {
    return _getArtistAlbumCatalog(artistId, ArtistParser.findSinglesCarousel);
  }

  Future<List<AlbumDetailed>> _getArtistAlbumCatalog(
    String artistId,
    dynamic Function(List<dynamic> carousels) carouselFinder,
  ) async {
    final artistData = await constructRequest(
      'browse',
      body: {'browseId': artistId},
    );
    final artistBasic = ArtistBasic(
      artistId: artistId,
      name: traverseString(artistData, ['header', 'title', 'text']) ?? '',
    );

    final carousels = traverseList(artistData, ['musicCarouselShelfRenderer']);
    final carousel = carouselFinder(carousels);
    if (carousel == null) return [];

    List<AlbumDetailed> fromCarousel() {
      return ArtistParser.parseCarouselContents(carousel)
          .map((item) => AlbumParser.parseArtistTopAlbum(item, artistBasic))
          .where((album) => album.albumId.isNotEmpty)
          .where(
            (album) =>
                album.artists.any((a) => a.artistId == artistId) ||
                album.artists.isEmpty,
          )
          .toList();
    }

    final browseBody = traverse(carousel, [
      'moreContentButton',
      'browseEndpoint',
    ]);
    if (browseBody is! Map) {
      return fromCarousel();
    }

    final browseMap = Map<String, dynamic>.from(browseBody);
    var pageData = await constructRequest('browse', body: browseMap);

    final seenIds = <String>{};
    final albums = <AlbumDetailed>[];

    void addFromPage(dynamic data, ArtistBasic credit) {
      for (final item in traverseList(data, ['musicTwoRowItemRenderer'])) {
        final album = AlbumParser.parseArtistAlbum(item, credit);
        if (album.albumId.isEmpty || seenIds.contains(album.albumId)) {
          continue;
        }
        if (album.artists.any((a) => a.artistId == artistId) ||
            album.artists.isEmpty) {
          seenIds.add(album.albumId);
          albums.add(album);
        }
      }
    }

    var pageCredit = ArtistBasic(
      artistId: artistId,
      name:
          traverseString(pageData, ['header', 'runs', 'text']) ??
          artistBasic.name,
    );
    addFromPage(pageData, pageCredit);

    const maxPages = 10;
    var pages = 1;
    String? previousToken;
    var token = longestContinuationToken(traverse(pageData, ['continuation']));

    while (shouldFollowContinuationToken(token, previousToken) &&
        pages < maxPages) {
      previousToken = token;
      final beforeCount = seenIds.length;
      pageData = await constructRequest(
        'browse',
        query: {'continuation': token!},
      );
      pages++;
      addFromPage(pageData, pageCredit);
      if (seenIds.length == beforeCount) break;
      token = longestContinuationToken(traverse(pageData, ['continuation']));
    }

    return albums;
  }

  /// Retrieves a list of videos by a specific artist.
  Future<List<VideoDetailed>> getArtistVideos(String artistId) async {
    final artistData = await constructRequest(
      'browse',
      body: {'browseId': artistId},
    );

    final carousels = traverseList(artistData, ['musicCarouselShelfRenderer']);
    final videosCarousels = carousels
        .where(ArtistParser.isVideosCarousel)
        .toList();
    if (videosCarousels.isEmpty) return [];

    final artistBasic = ArtistBasic(
      artistId: artistId,
      name: traverseString(artistData, ['header', 'title', 'text']) ?? '',
    );

    List<VideoDetailed> fromCarousels() {
      final allVideos = <VideoDetailed>[];
      for (final carousel in videosCarousels) {
        for (final item in ArtistParser.parseCarouselContents(carousel)) {
          allVideos.add(VideoParser.parseArtistTopVideo(item, artistBasic));
        }
      }
      return allVideos;
    }

    final browseBody = traverse(videosCarousels.first, [
      'moreContentButton',
      'browseEndpoint',
    ]);
    if (browseBody is! Map<String, dynamic>) {
      return fromCarousels();
    }

    final videosData = await constructRequest('browse', body: browseBody);

    // "Show all" for artist videos is a playlist shelf of list rows.
    final listItems = traverseList(videosData, [
      'musicResponsiveListItemRenderer',
    ]);
    if (listItems.isNotEmpty) {
      return listItems
          .map(VideoParser.parsePlaylistVideo)
          .whereType<VideoDetailed>()
          .toList();
    }

    final gridItems = traverseList(videosData, ['musicTwoRowItemRenderer']);
    if (gridItems.isNotEmpty) {
      return gridItems
          .map((item) => VideoParser.parseArtistTopVideo(item, artistBasic))
          .toList();
    }

    return fromCarousels();
  }

  /// Retrieves detailed information about an album given its album ID.
  ///
  /// Greyed-out tracks (`SongDetailed.isPlayable == false`) are resolved in
  /// parallel via [resolvePlayableVideoId]. When YouTube Music redirects to a
  /// replacement upload, [SongDetailed.videoId] becomes that id,
  /// [SongDetailed.originalVideoId] keeps the catalog id, and
  /// [SongDetailed.isPlayable] is set to `true`.
  Future<AlbumFull> getAlbum(String albumId) async {
    final data = await constructRequest("browse", body: {"browseId": albumId});
    final album = AlbumParser.parse(data, albumId);
    album.songs = await _resolveUnplayableAlbumSongs(album.songs);
    return album;
  }

  /// Fetches the YouTube Music watch page for [videoId] and returns the
  /// canonical video id when it differs (unavailable → replacement upload).
  ///
  /// Returns `null` when there is no redirect or the page cannot be parsed.
  Future<String?> resolvePlayableVideoId(String videoId) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(videoId)) {
      return null;
    }

    final uri = Uri.parse(
      'https://music.youtube.com/watch',
    ).replace(queryParameters: {'v': videoId});
    final cookieMap = await _loadCookiesForRequest(uri, forceSocs: true);
    final headers = {
      ..._baseHeaders,
      'accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'cookie': formatCookieHeader(cookieMap),
    };

    try {
      final response = await _client.get(uri, headers: headers);
      await saveSetCookiesFromResponse(
        cookieJar,
        uri,
        response,
        onSessionCookiesChanged: onSessionCookiesChanged,
        onLoginInfoWiped: _handleSessionRevoked,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      return playableVideoIdFromWatchHtml(response.body, videoId);
    } catch (_) {
      return null;
    }
  }

  Future<List<SongDetailed>> _resolveUnplayableAlbumSongs(
    List<SongDetailed> songs,
  ) async {
    if (songs.every((s) => s.isPlayable)) return songs;

    final resolved = await Future.wait(
      songs.map((song) async {
        if (song.isPlayable || song.videoId.isEmpty) return song;
        final replacement = await resolvePlayableVideoId(song.videoId);
        if (replacement == null || replacement == song.videoId) return song;
        return song.copyWith(
          videoId: replacement,
          isPlayable: true,
          originalVideoId: song.videoId,
        );
      }),
    );
    return resolved;
  }

  /// Retrieves detailed information about a playlist given its playlist ID.
  ///
  /// [limit] caps how many [PlaylistFull.tracks] are loaded (follows
  /// continuations). Use [getPlaylistVideos] to fetch the full track list.
  Future<PlaylistFull> getPlaylist(String playlistId, {int limit = 100}) async {
    var id = playlistId;
    if (id.startsWith('VL')) {
      id = id.substring(2);
    }

    // Song-radio chips (RDAMVM…) have no browse playlist header — build
    // metadata from the watch playlist queue instead.
    if (id.startsWith('RDAMVM') && id.length >= 17) {
      final videoId = id.substring(6);
      final watch = await getWatchPlaylist(videoId: videoId, playlistId: id);
      final tracks = watch.tracks
          .map(_watchTrackToVideoDetailed)
          .take(limit)
          .toList();
      final first = watch.tracks.isNotEmpty ? watch.tracks.first : null;
      return PlaylistFull(
        type: 'PLAYLIST',
        playlistId: 'VL$id',
        name: first?.title ?? id,
        artists: first?.artists ?? const [],
        videoCount: watch.tracks.length,
        thumbnails: first?.thumbnails ?? const [],
        tracks: tracks,
      );
    }

    final browseId = 'VL$id';
    final data = await constructRequest("browse", body: {"browseId": browseId});
    final tracks = await _collectPlaylistTracks(data, limit: limit);
    return PlaylistParser.parse(data, browseId, tracks: tracks);
  }

  /// Retrieves a list of videos from a playlist given its playlist ID.
  Future<List<VideoDetailed>> getPlaylistVideos(String playlistId) async {
    var id = playlistId;
    if (id.startsWith('VL')) {
      id = id.substring(2);
    }

    // Explore mood/genre grids mix curated playlists (RDCLAK5uy_…) with
    // song-radio chips (RDAMVM + videoId). The latter have no playlist shelf
    // on browse — load them via /next instead.
    if (id.startsWith('RDAMVM') && id.length >= 17) {
      final videoId = id.substring(6);
      final watch = await getWatchPlaylist(videoId: videoId, playlistId: id);
      return watch.tracks.map(_watchTrackToVideoDetailed).toList();
    }

    final browseId = 'VL$id';
    final playlistData = await constructRequest(
      "browse",
      body: {"browseId": browseId},
    );
    return _collectPlaylistTracks(playlistData);
  }

  /// Retrieves YouTube Music's track suggestions for an editable playlist.
  ///
  /// Pass [continuation] from [PlaylistFull.suggestionsContinuation] to avoid an
  /// extra browse call on initial load, or from a previous
  /// [PlaylistSuggestionsResult.continuation] to fetch a refreshed batch.
  Future<PlaylistSuggestionsResult> getPlaylistSuggestions(
    String playlistId, {
    String? continuation,
  }) async {
    final id = _normalizePlaylistId(playlistId);
    if (id.isEmpty || id.startsWith('RDAMVM')) {
      return const PlaylistSuggestionsResult(tracks: []);
    }

    var token = continuation;
    if (token == null || token.isEmpty) {
      final data = await constructRequest(
        "browse",
        body: {"browseId": 'VL$id'},
      );
      token = PlaylistParser.extractSuggestionsContinuation(data);
    }
    if (token == null || token.isEmpty) {
      return const PlaylistSuggestionsResult(tracks: []);
    }

    final contData = await constructRequest(
      "browse",
      query: {"continuation": token},
    );
    return PlaylistParser.parseSuggestionsPage(contData);
  }

  Future<List<VideoDetailed>> _collectPlaylistTracks(
    dynamic playlistData, {
    int? limit,
  }) async {
    final songs = List<dynamic>.from(
      traverseList(playlistData, [
        "musicPlaylistShelfRenderer",
        "musicResponsiveListItemRenderer",
      ]),
    );
    var continuation = PlaylistParser.extractShelfContinuation(playlistData);
    final seenTokens = <String>{};
    while (continuation != null &&
        continuation.isNotEmpty &&
        seenTokens.add(continuation) &&
        (limit == null || songs.length < limit)) {
      final songsData = await constructRequest(
        "browse",
        query: {"continuation": continuation},
      );
      final page = PlaylistParser.extractContinuationPage(songsData);
      songs.addAll(page.items);
      continuation = page.continuation;
    }

    final parsed = songs
        .map(VideoParser.parsePlaylistVideo)
        .whereType<VideoDetailed>();
    if (limit != null) {
      return parsed.take(limit).toList();
    }
    return parsed.toList();
  }

  VideoDetailed _watchTrackToVideoDetailed(WatchTrack track) {
    return VideoDetailed(
      type: 'SONG',
      videoId: track.videoId,
      name: track.title,
      artists: track.artists,
      duration: track.duration,
      thumbnails: track.thumbnails,
      isExplicit: track.isExplicit,
    );
  }

  /// Retrieves the home page sections with optional mood/activity chip filter.
  ///
  /// If [params] is provided (from a [BrowseChip.params]), the home page is
  /// filtered to show content matching that chip (e.g. "Energize", "Relax").
  /// Returns both the available chips and the (optionally filtered) sections.
  Future<BrowseHomeResult> getHome({String? params, String? browseId}) async {
    final data = await constructRequest(
      "browse",
      body: {"browseId": browseId ?? feMusicHome, "params": params},
    );
    final rawChips = traverseList(data, [
      "sectionListRenderer",
      "header",
      "chipCloudRenderer",
      "chips",
    ]);
    final chips = rawChips
        .map((c) => BrowseChip.fromMap(c as Map<String, dynamic>))
        .toList();

    final sections = traverseList(data, ["sectionListRenderer", "contents"]);
    String? previousContinuation;
    String? continuation = _sectionListContinuation(data);
    while (shouldFollowContinuationToken(continuation, previousContinuation)) {
      previousContinuation = continuation;
      final nextData = await constructRequest(
        "browse",
        body: {"continuation": continuation},
      );
      sections.addAll(
        traverseList(nextData, ["sectionListContinuation", "contents"]),
      );
      continuation = _sectionListContinuation(nextData);
    }

    final bgThumbnails = traverseList(data, [
      "background",
      "musicThumbnailRenderer",
      "thumbnail",
      "thumbnails",
    ]);
    final backgroundUrl = bgThumbnails.isNotEmpty
        ? (bgThumbnails[0] as Map)["url"] as String?
        : null;

    return BrowseHomeResult(
      chips: chips,
      sections: sections.map(Parser.parseHomeSection).toList(),
      backgroundUrl: backgroundUrl,
    );
  }

  /// Fetches "Moods & Genres" categories from YouTube Music Explore.
  Future<MoodCategoriesResult> getMoodCategories() async {
    final data = await constructRequest(
      'browse',
      body: {'browseId': feMusicMoodsAndGenres},
    );
    return ExploreParser.parseMoodCategories(data);
  }

  /// Retrieves playlists for a moods & genres [params] token from [getMoodCategories].
  ///
  /// The [params] value must be copied from a live [getMoodCategories] response;
  /// stale tokens return HTTP 404 from YouTube Music.
  Future<List<PlaylistDetailed>> getMoodPlaylists(String params) async {
    if (params.isEmpty) {
      throw Exception(
        'params is required — obtain it from getMoodCategories()',
      );
    }
    final data = await constructRequest(
      'browse',
      body: {'browseId': feMusicMoodsAndGenresCategory, 'params': params},
    );
    return ExploreParser.parseMoodPlaylists(data);
  }

  /// Gets latest charts: video playlists and top artists for [country] (ISO 3166-1 alpha-2, default `ZZ`).
  Future<ChartsResult> getCharts({String country = 'ZZ'}) async {
    final body = <String, dynamic>{'browseId': feMusicCharts};
    if (country.isNotEmpty) {
      body['formData'] = {
        'selectedValues': [country],
      };
    }
    final data = await constructRequest('browse', body: body);
    return ExploreParser.parseCharts(data, country: country);
  }

  /// Aggregated Explore hub (`FEmusic_explore`): new releases, new music
  /// videos, trending tracks, and quick moods & genres in a single request.
  Future<ExploreResult> getExplore() async {
    final data = await constructRequest(
      'browse',
      body: {'browseId': feMusicExplore},
    );
    return ExploreParser.parseExplore(data);
  }

  /// Latest albums/singles and music videos from YouTube Music's New Releases page.
  Future<NewReleasesResult> getNewReleases() async {
    final data = await constructRequest(
      'browse',
      body: {'browseId': feMusicNewReleases},
    );
    return ExploreParser.parseNewReleases(data);
  }

  /// Resolves an album audio playlist id (`OLAK5uy_…`) to its browse id (`MPREb_…`).
  Future<String?> getAlbumBrowseId(String audioPlaylistId) async {
    if (!audioPlaylistId.startsWith('OLAK5uy_')) {
      throw Exception('audioPlaylistId must start with OLAK5uy_');
    }

    final uri = Uri.parse(
      'https://music.youtube.com/playlist',
    ).replace(queryParameters: {'list': audioPlaylistId});
    final cookieMap = await _loadCookiesForRequest(uri, forceSocs: true);
    final headers = {..._baseHeaders, 'cookie': formatCookieHeader(cookieMap)};
    final response = await _client.get(uri, headers: headers);
    await saveSetCookiesFromResponse(
      cookieJar,
      uri,
      response,
      onSessionCookiesChanged: onSessionCookiesChanged,
      onLoginInfoWiped: _handleSessionRevoked,
    );
    final match = RegExp(r'MPREb_[a-zA-Z0-9_-]+').firstMatch(response.body);
    return match?.group(0);
  }

  /// Podcast show metadata and episodes.
  ///
  /// [playlistId] may be a bare playlist id (`PL…`) or a browse id (`MPSP…`).
  /// Pass [limit] to cap how many episodes are fetched (follows continuations).
  Future<PodcastFull> getPodcast(String playlistId, {int limit = 100}) async {
    final browseId = playlistId.startsWith('MPSP')
        ? playlistId
        : 'MPSP$playlistId';
    final data = await constructRequest('browse', body: {'browseId': browseId});
    final podcast = PodcastParser.parse(data, browseId);
    final episodes = List<PodcastEpisode>.from(podcast.episodes);
    var continuation = PodcastParser.continuationToken(data);

    while (continuation != null && episodes.length < limit) {
      final more = await constructRequest(
        'browse',
        query: {'continuation': continuation},
      );
      final wrapped = traverseList(more, [
        'musicShelfContinuation',
        'contents',
      ]);
      if (wrapped.isNotEmpty) {
        episodes.addAll(PodcastParser.parseEpisodeItems(wrapped));
      } else {
        episodes.addAll(
          traverseList(more, [
            'musicMultiRowListItemRenderer',
          ]).whereType<Map>().map(PodcastParser.parseEpisodeItem),
        );
      }

      dynamic next = traverse(more, ['continuation']);
      if (next is List && next.isNotEmpty) next = next[0];
      continuation = next is String && next.isNotEmpty ? next : null;
    }

    return PodcastFull(
      browseId: podcast.browseId,
      name: podcast.name,
      author: podcast.author,
      description: podcast.description,
      thumbnails: podcast.thumbnails,
      episodes: episodes.take(limit).toList(),
    );
  }

  /// Single podcast episode page.
  ///
  /// [videoId] may be a bare video id or a browse id (`MPED…`).
  Future<EpisodeFull> getEpisode(String videoId) async {
    final browseId = videoId.startsWith('MPED') ? videoId : 'MPED$videoId';
    final data = await constructRequest('browse', body: {'browseId': browseId});
    return PodcastParser.parseEpisode(data, browseId);
  }

  /// Retrieves a non-artist user channel (videos and playlists).
  Future<UserFull> getUser(String channelId) async {
    final data = await constructRequest(
      'browse',
      body: {'browseId': channelId},
    );
    return UserParser.parse(data, channelId);
  }

  /// Full playlist list for a user. [params] comes from [UserFull.playlistsParams].
  Future<List<PlaylistDetailed>> getUserPlaylists(
    String channelId,
    String params,
  ) async {
    final data = await constructRequest(
      'browse',
      body: {'browseId': channelId, 'params': params},
    );
    final user = UserParser.parse(data, channelId);
    final fromPage = UserParser.parsePlaylistsGrid(data, channelId, user.name);
    return fromPage.isNotEmpty ? fromPage : user.playlists;
  }

  /// Full video list for a user. [params] comes from [UserFull.videosParams].
  Future<List<VideoDetailed>> getUserVideos(
    String channelId,
    String params,
  ) async {
    final data = await constructRequest(
      'browse',
      body: {'browseId': channelId, 'params': params},
    );
    final user = UserParser.parse(data, channelId);
    final fromPage = UserParser.parseVideosGrid(data, channelId, user.name);
    return fromPage.isNotEmpty ? fromPage : user.videos;
  }

  /// Fetches one page of the signed-in user's YouTube Music Library.
  ///
  /// Defaults to [feMusicLibraryLanding]. Pass [continuation] for next-page or
  /// sort-reload tokens returned in [LibraryPageResult].
  Future<LibraryPageResult> getLibraryPage({
    String browseId = feMusicLibraryLanding,
    String? params,
    String? continuation,
  }) async {
    final body = <String, dynamic>{};
    if (continuation != null && continuation.isNotEmpty) {
      body['continuation'] = continuation;
    } else {
      body['browseId'] = browseId;
      if (params != null && params.isNotEmpty) {
        body['params'] = params;
      }
    }
    final data = await constructRequest('browse', body: body);
    return LibraryParser.parsePage(data);
  }

  /// Lists the signed-in user's playlists available to add [videoId] into.
  Future<List<PlaylistAddTarget>> getAddToPlaylistTargets(
    String videoId,
  ) async {
    _validateVideoId(videoId);
    final data = await constructRequest(
      'playlist/get_add_to_playlist',
      body: {
        'videoIds': [videoId],
        'excludeWatchLater': true,
      },
    );
    return LibraryParser.parseAddToPlaylistTargets(data);
  }

  /// Sets the signed-in user's rating (`like`, `dislike`, `indifferent`) on [videoId].
  Future<void> rateSong(String videoId, LikeStatus status) async {
    _validateVideoId(videoId);
    await constructRequest(
      _likeEndpointFor(status),
      body: {
        'target': {'videoId': videoId},
      },
    );
  }

  /// Saves (`LikeStatus.like`) or removes (`LikeStatus.indifferent`) a playlist,
  /// album (via its `playlistId`), or podcast in the user's YouTube Music Library.
  Future<void> ratePlaylist(String playlistId, LikeStatus status) async {
    final normalized = _normalizePlaylistId(playlistId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(playlistId, 'playlistId', 'Must not be empty');
    }
    await constructRequest(
      _likeEndpointFor(status),
      body: {
        'target': {'playlistId': normalized},
      },
    );
  }

  /// Subscribes (`subscribed: true`) or unsubscribes (`subscribed: false`) from an artist channel.
  ///
  /// For Official Artist Channels, pass `ArtistFull.channelId`
  /// (`subscribeButtonRenderer.channelId`) when available, as it may differ
  /// from `ArtistFull.artistId`.
  Future<void> setArtistSubscription(
    String channelId, {
    required bool subscribed,
  }) async {
    final normalized = _normalizeChannelId(channelId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(channelId, 'channelId', 'Must not be empty');
    }
    await constructRequest(
      subscribed ? 'subscription/subscribe' : 'subscription/unsubscribe',
      body: {
        'channelIds': [normalized],
        if (subscribed) 'params': 'EgIIAhgA',
      },
    );
  }

  /// Creates a new YouTube Music playlist and returns its `playlistId`.
  Future<String> createPlaylist(
    String title, {
    PlaylistPrivacy privacy = PlaylistPrivacy.private,
    List<String> videoIds = const [],
    String? description,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Must not be empty');
    }
    final data = await constructRequest(
      'playlist/create',
      body: {
        'title': trimmed,
        'privacyStatus': privacy.wireValue,
        if (videoIds.isNotEmpty) 'videoIds': videoIds,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
    _requireMutationSucceeded(data, 'playlist/create');
    final playlistId =
        (data is Map ? data['playlistId'] as String? : null) ??
        traverseString(data, ['playlist', 'playlistId']);
    if (playlistId == null || playlistId.isEmpty) {
      throw Exception('playlist/create answered without a playlistId');
    }
    return playlistId;
  }

  /// Appends [videoIds] to an owned YouTube Music playlist.
  ///
  /// When [allowDuplicates] is `false` (default), a `STATUS_FAILED` response
  /// indicating the track is already in the playlist is treated as an
  /// idempotent no-op. Set [allowDuplicates] to `true` to force adding with
  /// `DEDUPE_OPTION_SKIP`.
  Future<void> addVideosToPlaylist(
    String playlistId,
    List<String> videoIds, {
    bool allowDuplicates = false,
  }) async {
    final normalized = _normalizePlaylistId(playlistId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(playlistId, 'playlistId', 'Must not be empty');
    }
    if (videoIds.isEmpty) {
      throw ArgumentError.value(videoIds, 'videoIds', 'Must not be empty');
    }
    final data = await constructRequest(
      'browse/edit_playlist',
      body: {
        'playlistId': normalized,
        'actions': [
          for (final videoId in videoIds)
            {
              'action': 'ACTION_ADD_VIDEO',
              'addedVideoId': videoId,
              if (allowDuplicates) 'dedupeOption': 'DEDUPE_OPTION_SKIP',
            },
        ],
      },
    );
    if (!allowDuplicates &&
        data is Map &&
        data['status'] == 'STATUS_FAILED' &&
        _isDuplicateAddPlaylistResponse(data, videoIds)) {
      return;
    }
    _requireMutationSucceeded(data, 'browse/edit_playlist');
  }

  /// Removes an item from an owned YouTube Music playlist using its [setVideoId].
  Future<void> removeVideoFromPlaylist(
    String playlistId, {
    required String setVideoId,
    String? videoId,
  }) async {
    final normalized = _normalizePlaylistId(playlistId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(playlistId, 'playlistId', 'Must not be empty');
    }
    if (setVideoId.isEmpty) {
      throw ArgumentError.value(setVideoId, 'setVideoId', 'Must not be empty');
    }
    final data = await constructRequest(
      'browse/edit_playlist',
      body: {
        'playlistId': normalized,
        'actions': [
          {
            'action': 'ACTION_REMOVE_VIDEO',
            'setVideoId': setVideoId,
            if (videoId != null && videoId.isNotEmpty)
              'removedVideoId': videoId,
          },
        ],
      },
    );
    _requireMutationSucceeded(data, 'browse/edit_playlist');
  }

  /// Edits metadata (`title`, `description`, and/or `privacy`) of an owned
  /// YouTube Music playlist in a single `browse/edit_playlist` request.
  ///
  /// Passing an empty string for [description] clears the playlist description.
  /// At least one of [title], [description], or [privacy] must be provided.
  Future<void> editPlaylist(
    String playlistId, {
    String? title,
    String? description,
    PlaylistPrivacy? privacy,
  }) async {
    final normalized = _normalizePlaylistId(playlistId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(playlistId, 'playlistId', 'Must not be empty');
    }
    final actions = <Map<String, dynamic>>[];
    if (title != null) {
      final trimmedTitle = title.trim();
      if (trimmedTitle.isEmpty) {
        throw ArgumentError.value(title, 'title', 'Must not be empty');
      }
      actions.add({
        'action': 'ACTION_SET_PLAYLIST_NAME',
        'playlistName': trimmedTitle,
      });
    }
    if (description != null) {
      actions.add({
        'action': 'ACTION_SET_PLAYLIST_DESCRIPTION',
        'playlistDescription': description,
      });
    }
    if (privacy != null) {
      actions.add({
        'action': 'ACTION_SET_PLAYLIST_PRIVACY',
        'playlistPrivacy': privacy.wireValue,
      });
    }
    if (actions.isEmpty) {
      throw ArgumentError(
        'At least one of title, description, or privacy must be provided',
      );
    }
    final data = await constructRequest(
      'browse/edit_playlist',
      body: {'playlistId': normalized, 'actions': actions},
    );
    _requireMutationSucceeded(data, 'browse/edit_playlist');
  }

  /// Renames an owned YouTube Music playlist.
  Future<void> renamePlaylist(String playlistId, String title) =>
      editPlaylist(playlistId, title: title);

  /// Moves a track entry (identified by [setVideoId]) within an owned YouTube
  /// Music playlist before [beforeSetVideoId], or to the end when
  /// [beforeSetVideoId] is `null` or empty.
  Future<void> movePlaylistVideo(
    String playlistId, {
    required String setVideoId,
    String? beforeSetVideoId,
  }) async {
    final normalized = _normalizePlaylistId(playlistId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(playlistId, 'playlistId', 'Must not be empty');
    }
    final trimmedSetId = setVideoId.trim();
    if (trimmedSetId.isEmpty) {
      throw ArgumentError.value(setVideoId, 'setVideoId', 'Must not be empty');
    }
    final successor = beforeSetVideoId?.trim();
    if (successor != null && successor == trimmedSetId) {
      return;
    }
    final data = await constructRequest(
      'browse/edit_playlist',
      body: {
        'playlistId': normalized,
        'actions': [
          {
            'action': 'ACTION_MOVE_VIDEO_BEFORE',
            'setVideoId': trimmedSetId,
            if (successor != null && successor.isNotEmpty)
              'movedSetVideoIdSuccessor': successor,
          },
        ],
      },
    );
    _requireMutationSucceeded(data, 'browse/edit_playlist');
  }

  /// Removes an item from the signed-in user's YouTube Music history using its
  /// `REMOVE_FROM_HISTORY` [feedbackToken] from `FEmusic_history`.
  Future<void> removeHistoryItem(String feedbackToken) async {
    final trimmed = feedbackToken.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        feedbackToken,
        'feedbackToken',
        'Must not be empty',
      );
    }
    final data = await constructRequest(
      'feedback',
      body: {
        'feedbackTokens': [trimmed],
      },
    );
    _requireFeedbackSucceeded(data, 'feedback');
  }

  static void _requireFeedbackSucceeded(dynamic response, String operation) {
    if (response is! Map) {
      throw Exception('$operation failed: unexpected response');
    }
    if (response['error'] != null) {
      throw Exception('$operation failed: ${response['error']}');
    }
    _requireMutationSucceeded(response, operation);
    final responses = response['feedbackResponses'];
    if (responses is! List || responses.isEmpty) {
      throw Exception('$operation failed: missing feedbackResponses');
    }
    for (final entry in responses) {
      if (entry is! Map || entry['isProcessed'] != true) {
        throw Exception('$operation failed: feedback token was not processed');
      }
    }
  }

  /// Deletes an owned YouTube Music playlist.
  Future<void> deletePlaylist(String playlistId) async {
    final normalized = _normalizePlaylistId(playlistId);
    if (normalized.isEmpty) {
      throw ArgumentError.value(playlistId, 'playlistId', 'Must not be empty');
    }
    final data = await constructRequest(
      'playlist/delete',
      body: {'playlistId': normalized},
    );
    _requireMutationSucceeded(data, 'playlist/delete');
  }

  static void _validateVideoId(String videoId) {
    if (!RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(videoId)) {
      throw ArgumentError.value(videoId, 'videoId', 'Invalid videoId');
    }
  }

  static String _likeEndpointFor(LikeStatus status) => switch (status) {
    LikeStatus.like => 'like/like',
    LikeStatus.dislike => 'like/dislike',
    LikeStatus.indifferent => 'like/removelike',
  };

  static String _normalizePlaylistId(String id) {
    if (id.startsWith('VL')) return id.substring(2);
    if (id.startsWith('MPSP')) return id.substring(4);
    return id;
  }

  static String _normalizeChannelId(String id) {
    if (id.startsWith('MPLA')) return id.substring(4);
    return id;
  }

  static bool _isDuplicateAddPlaylistResponse(
    Map response,
    List<String> requestedVideoIds,
  ) {
    // YouTube Music returns STATUS_FAILED + confirmDialogRenderer whose confirm
    // button retries ACTION_ADD_VIDEO with DEDUPE_OPTION_SKIP when the video is
    // already in the playlist.
    final duplicateVideoIds = <String>{};
    var sawUntargetedDuplicateRetry = false;
    for (final endpoint in traverseList(response, ['playlistEditEndpoint'])) {
      if (endpoint is! Map) continue;
      final actions = endpoint['actions'];
      if (actions is! List) continue;
      for (final action in actions) {
        if (action is Map &&
            action['action'] == 'ACTION_ADD_VIDEO' &&
            action['dedupeOption'] == 'DEDUPE_OPTION_SKIP') {
          final vid = action['addedVideoId'] as String?;
          if (vid != null && vid.isNotEmpty) {
            duplicateVideoIds.add(vid);
          } else {
            sawUntargetedDuplicateRetry = true;
          }
        }
      }
    }
    if (duplicateVideoIds.isNotEmpty &&
        requestedVideoIds.every(duplicateVideoIds.contains)) {
      return true;
    }
    if (sawUntargetedDuplicateRetry && requestedVideoIds.length == 1) {
      return true;
    }

    // Some responses still populate playlistEditResults with added setVideoIds.
    final addedIds = <String>{};
    for (final result in traverseList(response, [
      'playlistEditVideoAddedResultData',
    ])) {
      if (result is! Map) continue;
      final vid = result['videoId'] as String?;
      final setId = result['setVideoId'] as String?;
      if (vid != null && vid.isNotEmpty && setId != null && setId.isNotEmpty) {
        addedIds.add(vid);
      }
    }
    return addedIds.isNotEmpty && requestedVideoIds.every(addedIds.contains);
  }

  static String? _extractMutationFailureDetail(Map response) {
    final parts = <String>[];
    for (final renderer in [
      ...traverseList(response, ['notificationActionRenderer']),
      ...traverseList(response, ['confirmDialogRenderer']),
    ]) {
      if (renderer is! Map) continue;
      for (final key in const ['responseText', 'title', 'dialogMessages']) {
        final node = renderer[key];
        final text = _runsToPlainText(node);
        if (text != null && text.isNotEmpty && !parts.contains(text)) {
          parts.add(text);
        }
      }
    }
    return parts.isEmpty ? null : parts.join(' - ');
  }

  static String? _runsToPlainText(dynamic node) {
    if (node is List) {
      final joined = node
          .map(_runsToPlainText)
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .join(' ');
      return joined.isEmpty ? null : joined;
    }
    if (node is! Map) return null;
    final simple = node['simpleText'];
    if (simple is String && simple.isNotEmpty) return simple;
    final runs = node['runs'];
    if (runs is List) {
      final text = runs
          .map((r) => r is Map ? r['text']?.toString() ?? '' : '')
          .join()
          .trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  /// Extracts the next-page token from the section list itself, ignoring
  /// unrelated chip/menu continuation payloads nested elsewhere in the page.
  static String? _sectionListContinuation(dynamic data) {
    for (final key in const [
      'sectionListRenderer',
      'sectionListContinuation',
    ]) {
      final raw = traverse(data, [key]);
      final renderers = <dynamic>[if (raw is Map) raw, if (raw is List) ...raw];
      for (final renderer in renderers) {
        if (renderer is! Map) continue;
        final continuations = renderer['continuations'];
        if (continuations is List) {
          for (final entry in continuations) {
            if (entry is! Map) continue;
            for (final kind in const [
              'nextContinuationData',
              'reloadContinuationData',
            ]) {
              final payload = entry[kind];
              if (payload is Map &&
                  payload['continuation'] is String &&
                  (payload['continuation'] as String).isNotEmpty) {
                return payload['continuation'] as String;
              }
            }
          }
        }
        final contents = renderer['contents'];
        if (contents is List) {
          for (final entry in contents.reversed) {
            if (entry is! Map) continue;
            final item = entry['continuationItemRenderer'];
            if (item is! Map) continue;
            final token = traverseString(item, [
              'continuationEndpoint',
              'continuationCommand',
              'token',
            ]);
            if (token != null && token.isNotEmpty) return token;
          }
        }
      }
    }
    return null;
  }

  static void _requireMutationSucceeded(dynamic response, String operation) {
    if (response is Map &&
        response['status'] is String &&
        response['status'] != 'STATUS_SUCCEEDED') {
      final detail = _extractMutationFailureDetail(response);
      final suffix = detail == null ? '' : ' ($detail)';
      throw Exception('$operation failed: ${response['status']}$suffix');
    }
  }

  @Deprecated('Use getHome() instead, which also provides available chips.')
  Future<List<HomeSection>> getHomeSections() async {
    final result = await getHome();
    return result.sections;
  }
}
