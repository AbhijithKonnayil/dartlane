import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_firebase/src/firebase_api.dart';
import 'package:dartlane_firebase/src/firebase_credentials.dart';
import 'package:dartlane_firebase/src/models/firebase_release.dart';
import 'package:http/http.dart' as http;

/// Finds the newest release of a Firebase app.
///
/// ```dart
/// final latest = await ctx.run(FirebaseGetLatestRelease(app: appId));
/// final next = (int.tryParse(latest?.buildVersion ?? '') ?? 0) + 1;
/// ```
///
/// The result is null when the app has no releases yet. That is a normal
/// outcome, not an error, so a first upload can start from build 1. Every other
/// failure throws: bad credentials or a refused request is an `ActionFailed`.
///
/// Signs in the same way as `FirebaseDistribute` (see [connectToFirebase]).
class FirebaseGetLatestRelease extends LaneAction<FirebaseRelease?> {
  /// Creates the action.
  const FirebaseGetLatestRelease({
    required this.app,
    this.serviceAccountFile,
    this.client,
  });

  /// The Firebase app ID, such as `1:1234567890:android:abc123`.
  final String app;

  /// The service account JSON file to sign in with.
  ///
  /// Defaults to the `GOOGLE_APPLICATION_CREDENTIALS` environment variable, and
  /// then to Application Default Credentials. See [connectToFirebase].
  final String? serviceAccountFile;

  /// An already authorized HTTP client to use instead of signing in.
  ///
  /// Mostly for tests. It is not closed by the action.
  final http.Client? client;

  @override
  String describe() => 'Get the latest Firebase release of $app';

  /// In a dry run: a placeholder release. Nothing is requested.
  ///
  /// It is never null, so a lane that reads the build number keeps working.
  /// The app ID is still checked.
  @override
  FirebaseRelease? dryRunResult(LaneContext ctx) => FirebaseRelease(
    name: '${firebaseAppName(app)}/releases/dry-run',
    displayVersion: '0.0.0',
    buildVersion: '0',
  );

  @override
  Future<FirebaseRelease?> run(LaneContext ctx) async {
    final appName = firebaseAppName(app);
    final owned = client == null;
    final web =
        client ??
        await connectToFirebase(ctx, serviceAccountFile: serviceAccountFile);
    try {
      final response = await web.get(
        Uri.parse('$firebaseHost/v1/$appName/releases?pageSize=1'),
      );
      final body = decodeFirebaseResponse(
        response,
        'list the releases of $app',
      );
      final releases = body['releases'];
      if (releases is! List || releases.isEmpty) {
        ctx.logger.info('  $app has no releases yet');
        return null;
      }
      final found = FirebaseRelease.fromJson(
        releases.first as Map<String, dynamic>,
      );
      ctx.logger.info(
        '  latest release: ${found.displayVersion ?? '?'} '
        '(${found.buildVersion ?? '?'})',
      );
      return found;
    } finally {
      if (owned) web.close();
    }
  }
}
