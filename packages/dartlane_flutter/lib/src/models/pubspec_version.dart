import 'package:dartlane_flutter/src/models/version_bump.dart';

/// A `version:` from `pubspec.yaml`, such as `1.2.3`, `1.2.3+45` or
/// `1.2.3-beta.1+45`.
class PubspecVersion {
  /// Creates a version.
  const PubspecVersion(
    this.major,
    this.minor,
    this.patch, {
    this.preRelease,
    this.build,
  });

  /// Parses [text]. Throws a [FormatException] if it is not a version.
  factory PubspecVersion.parse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) {
      throw FormatException('Not a valid version: "$text".');
    }
    return PubspecVersion(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      preRelease: match.group(4),
      build: match.group(5) == null ? null : int.parse(match.group(5)!),
    );
  }

  static final _pattern = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+(\d+))?$',
  );

  /// The major number.
  final int major;

  /// The minor number.
  final int minor;

  /// The patch number.
  final int patch;

  /// The pre-release part after `-`, such as `beta.1`, if any.
  final String? preRelease;

  /// The build number after `+`, if any.
  final int? build;

  /// This version after [kind] is applied.
  ///
  /// `major`, `minor` and `patch` reset the lower numbers and drop a
  /// pre-release part, and keep the build number. `build` adds one to the
  /// build number, starting at 1 when there is none.
  PubspecVersion bump(VersionBump kind) => switch (kind) {
    VersionBump.major => PubspecVersion(major + 1, 0, 0, build: build),
    VersionBump.minor => PubspecVersion(major, minor + 1, 0, build: build),
    VersionBump.patch => PubspecVersion(major, minor, patch + 1, build: build),
    VersionBump.build => PubspecVersion(
      major,
      minor,
      patch,
      preRelease: preRelease,
      build: (build ?? 0) + 1,
    ),
  };

  /// The version name without the build number, such as `1.2.3`. Suits
  /// `FlutterBuild.buildName`.
  String get name =>
      '$major.$minor.$patch${preRelease == null ? '' : '-$preRelease'}';

  /// The build number as text, or null. Suits `FlutterBuild.buildNumber`.
  String? get buildNumber => build?.toString();

  @override
  String toString() => build == null ? name : '$name+$build';
}
