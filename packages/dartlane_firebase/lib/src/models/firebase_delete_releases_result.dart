/// What `FirebaseDeleteReleases` deleted.
class FirebaseDeleteReleasesResult {
  /// Creates a result.
  const FirebaseDeleteReleasesResult({required this.deleted});

  /// The full names of the releases that were deleted, or in a dry run, that
  /// would be, as far as a dry run can tell. See
  /// `FirebaseDeleteReleases.dryRunResult`.
  final List<String> deleted;
}
