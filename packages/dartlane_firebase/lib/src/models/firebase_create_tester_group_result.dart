/// What `FirebaseCreateTesterGroup` did.
class FirebaseCreateTesterGroupResult {
  /// Creates a result.
  const FirebaseCreateTesterGroupResult({
    required this.alias,
    required this.name,
    required this.created,
    this.testersAdded = const [],
  });

  /// The group alias, as used in `FirebaseDistribute(groups: [...])`.
  final String alias;

  /// The full resource name, `projects/<number>/groups/<alias>`.
  final String name;

  /// Whether the group was created now. False if it already existed.
  final bool created;

  /// The emails that were added to the group.
  final List<String> testersAdded;
}
