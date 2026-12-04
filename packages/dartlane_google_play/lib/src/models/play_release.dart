/// One release on a Google Play track.
class PlayRelease {
  /// Creates a release.
  const PlayRelease({
    required this.versionCodes,
    required this.status,
    this.name,
    this.userFraction,
  });

  /// The version codes in the release.
  final List<int> versionCodes;

  /// The status as Google Play reports it: `draft`, `inProgress`, `halted` or
  /// `completed`.
  final String status;

  /// The release name. It is not the version name: Google Play only returns
  /// the name that was set when the release was created, which may be absent.
  final String? name;

  /// The fraction of users in a staged rollout, if there is one.
  final double? userFraction;
}
