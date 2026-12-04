/// What Firebase did with an upload.
enum ReleaseOutcome {
  /// A new release was created.
  created,

  /// An existing release was updated.
  updated,

  /// The same binary was already uploaded, so nothing changed.
  unmodified,
}

/// What `FirebaseDistribute` produced.
class DistributionResult {
  /// Creates a result.
  const DistributionResult({
    required this.releaseName,
    required this.outcome,
    required this.distributed,
    this.displayVersion,
    this.buildVersion,
    this.consoleUri,
    this.testingUri,
  });

  /// The full release name, `projects/<n>/apps/<id>/releases/<id>`.
  final String releaseName;

  /// Whether the release was created, updated or already there.
  final ReleaseOutcome outcome;

  /// Whether testers or groups were notified.
  ///
  /// False when none were given. That is not an error: the binary is uploaded.
  final bool distributed;

  /// The version name, such as `1.2.3`.
  final String? displayVersion;

  /// The build number, such as `45`.
  final String? buildVersion;

  /// The release page in the Firebase console.
  final String? consoleUri;

  /// The link testers use to install the release.
  final String? testingUri;
}
