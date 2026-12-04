/// The state a release is created in.
enum PlayReleaseStatus {
  /// Saved but not rolled out. The only status a draft app accepts.
  draft,

  /// Rolled out to a fraction of users; needs a user fraction.
  inProgress,

  /// A rollout that was stopped.
  halted,

  /// Rolled out to everyone on the track.
  completed,
}
