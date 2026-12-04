/// What `FirebaseDeleteTesterGroup` did.
class FirebaseDeleteTesterGroupResult {
  /// Creates a result.
  const FirebaseDeleteTesterGroupResult({
    required this.alias,
    required this.deleted,
  });

  /// The group alias.
  final String alias;

  /// Whether the group was deleted now. False if there was no such group.
  final bool deleted;
}
