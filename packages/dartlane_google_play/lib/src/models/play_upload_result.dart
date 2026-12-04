import 'package:dartlane_google_play/src/models/play_release_status.dart';
import 'package:dartlane_google_play/src/models/play_track.dart';

/// What `PlayUpload` produced.
class PlayUploadResult {
  /// Creates a result.
  const PlayUploadResult({
    required this.versionCode,
    required this.track,
    required this.status,
    required this.editId,
    this.sha256,
  });

  /// The version code Google Play assigned to the bundle.
  final int versionCode;

  /// The track the release is on.
  final PlayTrack track;

  /// The status of the release.
  final PlayReleaseStatus status;

  /// The edit that was committed.
  final String editId;

  /// The SHA-256 of the uploaded bundle, as reported by Google Play.
  final String? sha256;
}
