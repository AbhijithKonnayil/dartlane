import 'package:dartlane_google_play/src/models/play_release.dart';
import 'package:dartlane_google_play/src/models/play_track.dart';

/// What `PlayTrackVersions` read.
class PlayTrackVersionsResult {
  /// Creates a result.
  const PlayTrackVersionsResult({required this.track, required this.releases});

  /// The track that was read.
  final PlayTrack track;

  /// The releases on the track. Empty if the track has never had a release.
  final List<PlayRelease> releases;

  /// The highest version code on the track, or null if it has no release.
  int? get latestVersionCode {
    int? latest;
    for (final code in releases.expand((r) => r.versionCodes)) {
      if (latest == null || code > latest) latest = code;
    }
    return latest;
  }

  /// The release that holds [latestVersionCode], or null if the track has no
  /// release.
  PlayRelease? get latestRelease {
    final latest = latestVersionCode;
    if (latest == null) return null;
    return releases.firstWhere((r) => r.versionCodes.contains(latest));
  }
}
