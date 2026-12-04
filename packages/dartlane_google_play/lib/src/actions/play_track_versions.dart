import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_google_play/src/models/play_release.dart';
import 'package:dartlane_google_play/src/models/play_track.dart';
import 'package:dartlane_google_play/src/models/play_track_versions_result.dart';
import 'package:dartlane_google_play/src/play_api.dart';
import 'package:dartlane_google_play/src/play_credentials.dart';
import 'package:http/http.dart' as http;

/// Reads the releases on one Google Play track.
///
/// ```dart
/// final live = await ctx.run(
///   PlayTrackVersions(packageName: 'com.example.app'),
/// );
/// final next = (live.latestVersionCode ?? 0) + 1;
/// ```
///
/// It opens an edit, reads the track and deletes the edit. Nothing is
/// committed. A track that has never had a release gives an empty result, not
/// an error. To compare tracks, run the action once per track.
class PlayTrackVersions extends LaneAction<PlayTrackVersionsResult> {
  /// Creates the action.
  const PlayTrackVersions({
    required this.packageName,
    this.track = PlayTrack.production,
    this.serviceAccountFile,
    this.client,
  });

  /// The application ID, such as `com.example.app`.
  final String packageName;

  /// The track to read. Defaults to [PlayTrack.production].
  final PlayTrack track;

  /// The service account JSON file to sign in with.
  ///
  /// Defaults to the `GOOGLE_APPLICATION_CREDENTIALS` environment variable,
  /// and then to Application Default Credentials.
  final String? serviceAccountFile;

  /// An already authorized HTTP client to use instead of signing in.
  ///
  /// Mostly for tests. It is not closed by the action.
  final http.Client? client;

  @override
  String describe() => 'Read $track releases of $packageName on Google Play';

  /// In a dry run: an empty result. Opening an edit is a write as far as a dry
  /// run is concerned, so nothing is sent.
  @override
  PlayTrackVersionsResult dryRunResult(LaneContext ctx) {
    validatePlayPackageName(packageName);
    return PlayTrackVersionsResult(track: track, releases: const []);
  }

  @override
  Future<PlayTrackVersionsResult> run(LaneContext ctx) async {
    validatePlayPackageName(packageName);
    final owned = client == null;
    final web =
        client ??
        await connectToGooglePlay(ctx, serviceAccountFile: serviceAccountFile);
    try {
      final api = PlayApi(web, packageName);
      final editId = await api.openEdit();
      try {
        return await _read(api, editId);
      } finally {
        await api.discard(editId);
      }
    } finally {
      if (owned) web.close();
    }
  }

  Future<PlayTrackVersionsResult> _read(PlayApi api, String editId) async {
    final Map<String, dynamic> body;
    try {
      body = await api.json(
        'GET',
        '${api.app}/edits/$editId/tracks/${Uri.encodeComponent(track.name)}',
        null,
        'read the ${track.name} track',
      );
    } on PlayRequestFailed catch (error) {
      // Google Play answers 404 for a track that has never had a release.
      if (error.statusCode == 404) {
        return PlayTrackVersionsResult(track: track, releases: const []);
      }
      rethrow;
    }
    final releases = body['releases'];
    return PlayTrackVersionsResult(
      track: track,
      releases: [
        if (releases is List)
          for (final release in releases.whereType<Map<String, dynamic>>())
            PlayRelease(
              versionCodes: [
                for (final code in release['versionCodes'] as List? ?? const [])
                  ?int.tryParse('$code'),
              ],
              status: release['status'] as String? ?? 'unknown',
              name: release['name'] as String?,
              userFraction: (release['userFraction'] as num?)?.toDouble(),
            ),
      ],
    );
  }
}
