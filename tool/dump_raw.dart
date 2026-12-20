// ignore_for_file: avoid_print
//
// Debug utility to inspect the *raw* Innertube JSON responses returned by
// YouTube Music, so new/undocumented fields can be discovered and compared
// against what the parsers in lib/parsers currently extract.
//
// Usage (run from the package root):
//   dart run tool/dump_raw.dart config
//   dart run tool/dump_raw.dart search "Eminem Kill You"
//   dart run tool/dump_raw.dart search-filter "Eg-..." "query"
//   dart run tool/dump_raw.dart player dQw4w9WgXcQ
//   dart run tool/dump_raw.dart next dQw4w9WgXcQ
//   dart run tool/dump_raw.dart watch dQw4w9WgXcQ [playlistId]
//   dart run tool/dump_raw.dart browse UCuAXFkgsw1L7xaCfnd5JJOw
//   dart run tool/dump_raw.dart home
//   dart run tool/dump_raw.dart suggestions "faded"
//   dart run tool/dump_raw.dart charts [US|ZZ|...]
//   dart run tool/dump_raw.dart moods
//   dart run tool/dump_raw.dart explore
//   dart run tool/dump_raw.dart new-releases
//   dart run tool/dump_raw.dart lyrics dQw4w9WgXcQ
//   dart run tool/dump_raw.dart timed-lyrics dQw4w9WgXcQ
//   dart run tool/dump_raw.dart credits fRyhqobl0sk
//   dart run tool/dump_raw.dart related dQw4w9WgXcQ
//   dart run tool/dump_raw.dart account --cookies-env YTM_COOKIES
//   dart run tool/dump_raw.dart library [landing|playlists|songs|albums|artists|subscriptions|podcasts|history|FEmusic_*] --cookies-file tool/.cookies
//   dart run tool/dump_raw.dart add-to-playlist dQw4w9WgXcQ --cookies-file tool/.cookies
//   dart run tool/dump_raw.dart raw <endpoint> '<json-body>' [--inspect] [--sanitize]
//
// Global flags (may appear anywhere in argv):
//   --cookies-env <VAR>    Read Cookie header from an environment variable
//   --cookies-file <PATH>  Read Cookie header from a local file
//   --gl <COUNTRY>         Override GL country code (e.g. US, IT)
//   --hl <LANG>            Override HL language code (e.g. en, it)
//   --inspect              Print schema report (renderers, page/video types, FEmusic_*)
//   --sanitize             Strip tracking noise & redact PII; writes *_sanitized.json
//
// Output is written as pretty-printed JSON to tool/output/<endpoint>_<arg>.json
import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/dart_ytmusic_api.dart';
import 'package:http/http.dart' as http;

import 'schema_inspector.dart';

const Map<String, String> _librarySectionBrowseIds = {
  'landing': feMusicLibraryLanding,
  'playlists': feMusicLikedPlaylists,
  'songs': feMusicLikedVideos,
  'albums': feMusicLikedAlbums,
  'artists': feMusicLibraryArtists,
  'subscriptions': feMusicLibrarySubscriptions,
  'podcasts': feMusicLibraryPodcasts,
  'history': feMusicHistory,
};

class _CliOptions {
  String? cookies;
  String? gl;
  String? hl;
  bool inspect = false;
  bool sanitize = false;
  final List<String> positional = [];
}

_CliOptions _parseArgs(List<String> args) {
  final opts = _CliOptions();
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    switch (arg) {
      case '--inspect':
        opts.inspect = true;
      case '--sanitize':
        opts.sanitize = true;
      case '--cookies-env':
        if (i + 1 >= args.length) {
          throw ArgumentError(
            '--cookies-env requires an environment variable name',
          );
        }
        final envName = args[++i];
        final value = Platform.environment[envName];
        if (value == null || value.trim().isEmpty) {
          throw StateError('Environment variable $envName is empty or not set');
        }
        opts.cookies = value.trim();
      case '--cookies-file':
        if (i + 1 >= args.length) {
          throw ArgumentError('--cookies-file requires a file path');
        }
        final file = File(args[++i]);
        if (!file.existsSync()) {
          throw StateError('Cookies file not found: ${file.path}');
        }
        opts.cookies = file.readAsStringSync().trim();
      case '--gl':
        if (i + 1 >= args.length) {
          throw ArgumentError('--gl requires a country code');
        }
        opts.gl = args[++i];
      case '--hl':
        if (i + 1 >= args.length) {
          throw ArgumentError('--hl requires a language code');
        }
        opts.hl = args[++i];
      default:
        opts.positional.add(arg);
    }
  }
  return opts;
}

Future<void> _writeJson(
  String name,
  dynamic data, {
  bool sanitized = false,
}) async {
  final dir = Directory('tool/output');
  if (!dir.existsSync()) dir.createSync(recursive: true);

  final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  final suffix = sanitized ? '_sanitized' : '';
  final file = File('${dir.path}/$safeName$suffix.json');
  await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  print('wrote ${file.path}');
}

Future<String?> _findWatchTabBrowseId(
  YTMusic yt,
  String videoId,
  String targetPageType,
) async {
  final next = await yt.constructRequest('next', body: {'videoId': videoId});
  final tabs =
      next?['contents']?['singleColumnMusicWatchNextResultsRenderer']?['tabbedRenderer']?['watchNextTabbedResultsRenderer']?['tabs'];
  if (tabs is! List) return null;
  for (final tab in tabs) {
    if (tab?['tabRenderer']?['unselectable'] != null) continue;
    final endpoint = tab?['tabRenderer']?['endpoint']?['browseEndpoint'];
    if (endpoint?['browseEndpointContextSupportedConfigs']?['browseEndpointContextMusicConfig']?['pageType'] ==
        targetPageType) {
      return endpoint['browseId'] as String?;
    }
  }
  return null;
}

void _printConfigSummary(YTMusic yt) {
  String present(String key) {
    final value = yt.config[key] ?? '';
    return value.isEmpty ? 'empty' : 'set (${value.length} chars)';
  }

  print('=== Live YTMusic Config Summary ===');
  print('hasInitialized: ${yt.hasInitialized}');
  print('INNERTUBE_API_VERSION: ${yt.config['INNERTUBE_API_VERSION'] ?? ''}');
  print('INNERTUBE_CLIENT_NAME: ${yt.config['INNERTUBE_CLIENT_NAME'] ?? ''}');
  print(
    'INNERTUBE_CONTEXT_CLIENT_NAME: ${yt.config['INNERTUBE_CONTEXT_CLIENT_NAME'] ?? ''}',
  );
  print(
    'INNERTUBE_CLIENT_VERSION: ${yt.config['INNERTUBE_CLIENT_VERSION'] ?? ''}',
  );
  print('GL: ${yt.config['GL'] ?? ''}');
  print('HL: ${yt.config['HL'] ?? ''}');
  print('LOGGED_IN: ${yt.config['LOGGED_IN'] ?? ''}');
  print('INNERTUBE_API_KEY: ${present('INNERTUBE_API_KEY')}');
  print('VISITOR_DATA: ${present('VISITOR_DATA')}');
  print('USER_SESSION_ID: ${present('USER_SESSION_ID')}');
  print('DATASYNC_ID: ${present('DATASYNC_ID')}');
  print('SESSION_INDEX: ${present('SESSION_INDEX')}');
  print('DELEGATED_SESSION_ID: ${present('DELEGATED_SESSION_ID')}');
  print('ANDROID_CLIENT_NAME (override): $androidClientName');
  print('ANDROID_CLIENT_VERSION (override): $androidClientVersion');
}

void main(List<String> args) async {
  final opts = _parseArgs(args);
  if (opts.positional.isEmpty) {
    print(
      'Usage: dart run tool/dump_raw.dart '
      '<config|search|search-filter|player|next|watch|browse|home|suggestions|'
      'charts|moods|explore|new-releases|lyrics|timed-lyrics|credits|related|account|library|'
      'add-to-playlist|raw> [arg] [arg2] '
      '[--cookies-env VAR | --cookies-file PATH] [--gl CC] [--hl LANG] '
      '[--inspect] [--sanitize]',
    );
    exit(64);
  }

  final endpoint = opts.positional[0];
  final arg = opts.positional.length > 1 ? opts.positional[1] : null;
  final arg2 = opts.positional.length > 2 ? opts.positional[2] : null;

  final httpClient = http.Client();
  try {
    final yt = YTMusic.withClient(httpClient: httpClient);
    await yt.initialize(cookies: opts.cookies, gl: opts.gl, hl: opts.hl);

    if (endpoint == 'config') {
      _printConfigSummary(yt);
      return;
    }

    dynamic data;
    switch (endpoint) {
      case 'search':
        if (arg == null) throw ArgumentError('search requires a query');
        data = await yt.constructRequest(
          'search',
          body: {'query': arg, 'params': null},
        );
      case 'search-filter':
        if (arg == null || arg2 == null) {
          throw ArgumentError(
            'search-filter requires params and query, e.g. dart run tool/dump_raw.dart search-filter "Eg-..." "query"',
          );
        }
        data = await yt.constructRequest(
          'search',
          body: {'query': arg2, 'params': arg},
        );
      case 'player':
        if (arg == null) throw ArgumentError('player requires a videoId');
        data = await yt.constructRequest('player', body: {'videoId': arg});
      case 'next':
        if (arg == null) throw ArgumentError('next requires a videoId');
        data = await yt.constructRequest(
          'next',
          body: {
            'videoId': arg,
            'playlistId': 'RDAMVM$arg',
            'isAudioOnly': true,
          },
        );
      case 'watch':
        if (arg == null) throw ArgumentError('watch requires a videoId');
        data = await yt.constructRequest(
          'next',
          body: {'videoId': arg, 'playlistId': ?arg2, 'isAudioOnly': true},
        );
      case 'browse':
        if (arg == null) throw ArgumentError('browse requires a browseId');
        data = await yt.constructRequest('browse', body: {'browseId': arg});
      case 'home':
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': feMusicHome},
        );
      case 'suggestions':
        if (arg == null) throw ArgumentError('suggestions requires a query');
        data = await yt.constructRequest(
          'music/get_search_suggestions',
          body: {'input': arg},
        );
      case 'charts':
        final country = arg ?? 'ZZ';
        data = await yt.constructRequest(
          'browse',
          body: {
            'browseId': feMusicCharts,
            'formData': {
              'selectedValues': [country],
            },
          },
        );
      case 'moods':
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': feMusicMoodsAndGenres},
        );
      case 'explore':
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': feMusicExplore},
        );
      case 'new-releases':
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': feMusicNewReleases},
        );
      case 'lyrics':
        if (arg == null) throw ArgumentError('lyrics requires a videoId');
        final browseId = await _findWatchTabBrowseId(
          yt,
          arg,
          'MUSIC_PAGE_TYPE_TRACK_LYRICS',
        );
        if (browseId == null) throw StateError('No lyrics tab for $arg');
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': browseId},
        );
      case 'timed-lyrics':
        if (arg == null) throw ArgumentError('timed-lyrics requires a videoId');
        final browseId = await _findWatchTabBrowseId(
          yt,
          arg,
          'MUSIC_PAGE_TYPE_TRACK_LYRICS',
        );
        if (browseId == null) throw StateError('No lyrics tab for $arg');
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': browseId},
          options: ClientRequestOptions(
            clientName: androidClientName,
            clientVersion: androidClientVersion,
          ),
        );
      case 'credits':
        if (arg == null) throw ArgumentError('credits requires a videoId');
        final cleanId = arg.startsWith(trackCreditsBrowsePrefix)
            ? arg.substring(trackCreditsBrowsePrefix.length)
            : arg;
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': '$trackCreditsBrowsePrefix$cleanId'},
        );
      case 'related':
        if (arg == null) throw ArgumentError('related requires a videoId');
        final browseId = await _findWatchTabBrowseId(
          yt,
          arg,
          'MUSIC_PAGE_TYPE_TRACK_RELATED',
        );
        if (browseId == null) throw StateError('No related tab for $arg');
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': browseId},
        );
      case 'account':
        data = await yt.constructRequest('account/account_menu');
      case 'library':
        final browseId = arg == null
            ? feMusicLibraryLanding
            : (_librarySectionBrowseIds[arg] ?? arg);
        data = await yt.constructRequest(
          'browse',
          body: {'browseId': browseId},
        );
      case 'add-to-playlist':
        if (arg == null) {
          throw ArgumentError('add-to-playlist requires a videoId');
        }
        data = await yt.constructRequest(
          'playlist/get_add_to_playlist',
          body: {
            'videoIds': [arg],
            'excludeWatchLater': true,
          },
        );
      case 'raw':
        if (arg == null || arg2 == null) {
          throw ArgumentError(
            "raw requires an endpoint and JSON body, e.g. dart run tool/dump_raw.dart raw browse '{\"browseId\":\"FEmusic_explore\"}'",
          );
        }
        final decoded = jsonDecode(arg2);
        if (decoded is! Map<String, dynamic>) {
          throw ArgumentError('raw JSON body must be an object');
        }
        data = await yt.constructRequest(arg, body: decoded);
      default:
        throw ArgumentError('Unknown endpoint: $endpoint');
    }

    if (opts.inspect) {
      print(inspectInnertubeSchema(data).formatSummary());
    }

    final output = opts.sanitize ? sanitizeInnertubeJson(data) : data;
    final suffix = switch (endpoint) {
      'search-filter' => '${arg}_${arg2 ?? 'raw'}',
      'watch' => arg2 == null ? (arg ?? 'raw') : '${arg}_$arg2',
      'charts' => arg ?? 'ZZ',
      'library' => arg ?? 'landing',
      'raw' => arg ?? 'raw',
      _ => arg ?? 'raw',
    };
    await _writeJson('${endpoint}_$suffix', output, sanitized: opts.sanitize);
  } finally {
    httpClient.close();
  }
}
