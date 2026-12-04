import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_firebase/src/firebase_api.dart';
import 'package:dartlane_firebase/src/firebase_credentials.dart';
import 'package:dartlane_firebase/src/firebase_inputs.dart';
import 'package:dartlane_firebase/src/firebase_latest_release.dart';
import 'package:http/http.dart' as http;

/// The most releases the API lists in one page.
const _pageSize = 100;

/// The most releases the API deletes in one `batchDelete` call.
const _deleteBatchSize = 100;

/// What [FirebaseDeleteReleases] deleted.
class FirebaseDeleteReleasesResult {
  /// Creates a result.
  const FirebaseDeleteReleasesResult({required this.deleted});

  /// The full names of the releases that were deleted, or in a dry run, that
  /// would be, as far as a dry run can tell. See
  /// [FirebaseDeleteReleases.dryRunResult].
  final List<String> deleted;
}

/// Deletes releases of a Firebase app, so a project that distributes on every
/// commit does not pile up old builds.
///
/// You must say what to delete. There is no default, and no way to delete every
/// release:
///
/// ```dart
/// // Keep the 20 newest releases, delete the rest.
/// await ctx.run(FirebaseDeleteReleases(app: appId, keepNewest: 20));
///
/// // Delete these releases. A release ID or a full release name both work.
/// await ctx.run(FirebaseDeleteReleases(app: appId, releases: ['0abc123']));
/// ```
///
/// Give exactly one of [keepNewest] and [releases]; giving neither or both is
/// a [UserError]. [keepNewest] must be at least 1.
///
/// This cannot be undone. To see what would go first, call [plan], or run the
/// lane with `--dry-run`. Returns the names of the deleted releases. A refused
/// request, such as an unknown release, is an `ActionFailed`, and releases in
/// an earlier batch are already gone.
///
/// Signs in the same way as `FirebaseDistribute` (see [connectToFirebase]).
class FirebaseDeleteReleases extends LaneAction<FirebaseDeleteReleasesResult> {
  /// Creates the action.
  const FirebaseDeleteReleases({
    required this.app,
    this.keepNewest,
    this.releases = const [],
    this.serviceAccountFile,
    this.client,
  });

  /// The Firebase app ID, such as `1:1234567890:android:abc123`.
  final String app;

  /// Delete every release except the newest this many. At least 1.
  final int? keepNewest;

  /// The releases to delete: release IDs, or full names
  /// (`projects/<n>/apps/<id>/releases/<id>`) of this app.
  final List<String> releases;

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
  String describe() {
    final keep = keepNewest;
    if (keep != null) {
      return 'Delete all but the newest $keep Firebase release(s) of $app';
    }
    final names = _named();
    return 'Delete ${names.length} Firebase release(s) of $app: '
        '${names.map((n) => n.split('/').last).join(', ')}';
  }

  /// In a dry run: the releases that would be deleted, if they are named.
  /// Nothing is requested, and nothing is deleted.
  ///
  /// With [keepNewest] a dry run cannot know which releases that is without
  /// asking Firebase, so the list is empty. Use [plan] to look it up.
  /// The app ID and the selection are still checked.
  @override
  FirebaseDeleteReleasesResult dryRunResult(LaneContext ctx) {
    final appName = firebaseAppName(app);
    _check();
    return FirebaseDeleteReleasesResult(
      deleted: keepNewest == null ? _named(appName) : const [],
    );
  }

  /// The names of the releases this action would delete right now. Deletes
  /// nothing.
  ///
  /// It only reads, so it is safe in a dry run, and a lane can print it before
  /// the real step.
  Future<List<String>> plan(LaneContext ctx) async {
    final appName = firebaseAppName(app);
    _check();
    return withFirebaseClient(
      ctx,
      client,
      serviceAccountFile,
      (web) => _select(web, appName),
    );
  }

  @override
  Future<FirebaseDeleteReleasesResult> run(LaneContext ctx) async {
    final appName = firebaseAppName(app);
    _check();
    return withFirebaseClient(ctx, client, serviceAccountFile, (web) async {
      final doomed = await _select(web, appName);
      if (doomed.isEmpty) {
        ctx.logger.info('  nothing to delete');
        return const FirebaseDeleteReleasesResult(deleted: []);
      }
      final deleted = <String>[];
      for (final batch in firebaseBatches(doomed, _deleteBatchSize)) {
        await sendFirebaseJson(
          web,
          'POST',
          '$firebaseHost/v1/$appName/releases:batchDelete',
          {'names': batch},
          'delete the releases of $app',
        );
        deleted.addAll(batch);
      }
      ctx.logger.info('  deleted ${deleted.length} release(s)');
      return FirebaseDeleteReleasesResult(deleted: deleted);
    });
  }

  void _check() {
    final keep = keepNewest;
    if (keep == null && releases.isEmpty) {
      throw const UserError(
        'FirebaseDeleteReleases needs to be told what to delete.',
        hint: 'Give keepNewest, or the releases to delete.',
      );
    }
    if (keep != null && releases.isNotEmpty) {
      throw const UserError(
        'Both keepNewest and releases were given.',
        hint: 'Use one of them.',
      );
    }
    if (keep != null && keep < 1) {
      throw UserError(
        'keepNewest is $keep; it must be at least 1.',
        hint: 'This action never deletes every release.',
      );
    }
    if (keep == null) _named();
  }

  /// The full names of [releases], checked to belong to [app].
  List<String> _named([String? appName]) {
    final prefix = '${appName ?? firebaseAppName(app)}/releases/';
    final names = <String>{};
    for (final raw in releases) {
      final release = raw.trim();
      final id = release.startsWith('projects/')
          ? (release.startsWith(prefix) ? release.substring(prefix.length) : '')
          : release;
      if (id.isEmpty || id.contains('/') || id.contains(RegExp(r'\s'))) {
        throw UserError(
          '"$raw" is not a release of $app.',
          hint:
              'Give the release ID, or a full name that starts with '
              '${prefix.substring(0, prefix.length - 1)}.',
        );
      }
      names.add('$prefix$id');
    }
    return names.toList();
  }

  Future<List<String>> _select(http.Client web, String appName) async {
    final keep = keepNewest;
    if (keep == null) return _named(appName);

    final all = <FirebaseRelease>[];
    String? token;
    do {
      final paging = token == null
          ? ''
          : '&pageToken=${Uri.encodeQueryComponent(token)}';
      final query = 'pageSize=$_pageSize$paging';
      final body = decodeFirebaseResponse(
        await web.get(Uri.parse('$firebaseHost/v1/$appName/releases?$query')),
        'list the releases of $app',
      );
      final page = body['releases'];
      if (page is List) {
        all.addAll(
          page.whereType<Map<String, dynamic>>().map(FirebaseRelease.fromJson),
        );
      }
      final next = body['nextPageToken'];
      token = next is String && next.isNotEmpty ? next : null;
    } while (token != null);

    // Newest first. Firebase already returns them that way; sorting makes the
    // choice of what to keep independent of that.
    if (all.every((r) => r.createTime != null)) {
      all.sort((a, b) => b.createTime!.compareTo(a.createTime!));
    }
    return [for (final r in all.skip(keep)) r.name];
  }
}
