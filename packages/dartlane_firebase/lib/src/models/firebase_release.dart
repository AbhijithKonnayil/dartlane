import 'package:dartlane_core/dartlane_core.dart';

/// A release in Firebase App Distribution.
class FirebaseRelease {
  /// Creates a release.
  const FirebaseRelease({
    required this.name,
    this.displayVersion,
    this.buildVersion,
    this.createTime,
    this.consoleUri,
    this.testingUri,
    this.releaseNotes,
  });

  /// Reads a release from the API's JSON.
  ///
  /// Throws an `ActionFailed` if it has no name.
  factory FirebaseRelease.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String?;
    if (name == null) {
      throw const ActionFailed('Firebase returned a release without a name.');
    }
    final notes = json['releaseNotes'];
    return FirebaseRelease(
      name: name,
      displayVersion: json['displayVersion'] as String?,
      buildVersion: json['buildVersion'] as String?,
      createTime: DateTime.tryParse(json['createTime'] as String? ?? ''),
      consoleUri: json['firebaseConsoleUri'] as String?,
      testingUri: json['testingUri'] as String?,
      releaseNotes: notes is Map<String, dynamic>
          ? notes['text'] as String?
          : null,
    );
  }

  /// The full release name, `projects/<n>/apps/<id>/releases/<id>`.
  final String name;

  /// The version name, such as `1.2.3`.
  final String? displayVersion;

  /// The build number, such as `45`.
  final String? buildVersion;

  /// When Firebase created the release.
  final DateTime? createTime;

  /// The release page in the Firebase console.
  final String? consoleUri;

  /// The link testers use to install the release.
  final String? testingUri;

  /// The release notes shown to testers.
  final String? releaseNotes;
}
