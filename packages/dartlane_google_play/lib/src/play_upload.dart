import 'dart:async';
import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_google_play/src/play_api.dart';
import 'package:dartlane_google_play/src/play_credentials.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// The longest release note Google Play accepts, per language.
const _maxNotesLength = 500;

final _packageName = RegExp(
  r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$',
);

/// Throws a [UserError] unless [name] looks like an application ID.
void validatePlayPackageName(String name) {
  if (!_packageName.hasMatch(name)) {
    throw UserError(
      'Invalid package name "$name".',
      hint: 'It looks like com.example.app and is the application ID.',
    );
  }
}

/// A Google Play release track.
class PlayTrack {
  const PlayTrack._(this.name);

  /// A closed or custom track, by the name shown in Play Console.
  const PlayTrack.custom(this.name);

  /// Looks a track up by name; unknown names become custom tracks.
  factory PlayTrack.parse(String name) => switch (name) {
    'internal' => internal,
    'alpha' => alpha,
    'beta' => beta,
    'production' => production,
    _ => PlayTrack.custom(name),
  };

  /// Internal testing.
  static const internal = PlayTrack._('internal');

  /// Closed testing (the default closed track).
  static const alpha = PlayTrack._('alpha');

  /// Open testing.
  static const beta = PlayTrack._('beta');

  /// Production.
  static const production = PlayTrack._('production');

  /// The track name sent to the API.
  final String name;

  @override
  String toString() => name;
}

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

/// What [PlayUpload] produced.
class PlayUploadResult {
  /// Creates a result.
  const PlayUploadResult({
    required this.versionCode,
    required this.track,
    required this.status,
    required this.editId,
    this.sha256,
  });

  /// The version code Google Play assigned to the bundle.
  final int versionCode;

  /// The track the release is on.
  final PlayTrack track;

  /// The status of the release.
  final PlayReleaseStatus status;

  /// The edit that was committed.
  final String editId;

  /// The SHA-256 of the uploaded bundle, as reported by Google Play.
  final String? sha256;
}

/// Uploads an Android App Bundle to a Google Play track and commits the
/// release.
///
/// ```dart
/// final build = await ctx.run(FlutterBuild.appBundle());
/// await ctx.run(PlayUpload(build.path, packageName: 'com.example.app'));
/// ```
///
/// It opens an edit, uploads the bundle, optionally the mapping file, sets the
/// release on the track, validates and commits. If anything fails after the
/// edit is opened, the edit is deleted so nothing is half applied.
///
/// The app must already exist in Play Console and have had one manual upload.
/// Every failure throws, so the lane fails.
class PlayUpload extends LaneAction<PlayUploadResult> {
  /// Creates the action.
  const PlayUpload(
    this.binary, {
    required this.packageName,
    this.track = PlayTrack.internal,
    this.status = PlayReleaseStatus.completed,
    this.userFraction,
    this.releaseName,
    this.releaseNotes = const {},
    this.mappingFile,
    this.uploadTimeout = const Duration(minutes: 10),
    this.serviceAccountFile,
    this.client,
  });

  /// The `.aab` file to upload.
  final String binary;

  /// The application ID, such as `com.example.app`.
  final String packageName;

  /// The track to release on. Defaults to [PlayTrack.internal].
  final PlayTrack track;

  /// The release status. Defaults to [PlayReleaseStatus.completed].
  final PlayReleaseStatus status;

  /// The fraction of users to roll out to, between 0 and 1 exclusive.
  ///
  /// Required for [PlayReleaseStatus.inProgress] and allowed only there.
  final double? userFraction;

  /// A name for the release. Google Play uses the version name if unset.
  final String? releaseName;

  /// Release notes by language tag, such as `en-US`. At most 500 characters
  /// each.
  final Map<String, String> releaseNotes;

  /// The R8/ProGuard `mapping.txt`, uploaded so crash reports are readable.
  final String? mappingFile;

  /// How long each upload may take before the action fails.
  final Duration uploadTimeout;

  /// The service account JSON file to sign in with.
  ///
  /// Defaults to the `GOOGLE_APPLICATION_CREDENTIALS` environment variable,
  /// and then to Application Default Credentials.
  final String? serviceAccountFile;

  /// An already authorized HTTP client to use instead of signing in.
  ///
  /// Mostly for tests. It is not closed by the action.
  final http.Client? client;

  @override
  String describe() => 'Upload $binary to Google Play $packageName ($track)';

  /// In a dry run: a placeholder result. Nothing is uploaded.
  ///
  /// The arguments are still checked. The files are not: in a dry run the
  /// build that makes them did not run.
  @override
  PlayUploadResult dryRunResult(LaneContext ctx) {
    _validate();
    return PlayUploadResult(
      versionCode: 0,
      track: track,
      status: status,
      editId: 'dry-run',
    );
  }

  @override
  Future<PlayUploadResult> run(LaneContext ctx) async {
    _validate();
    final file = _checkFile(binary, 'Cannot upload');
    final mapping = mappingFile == null
        ? null
        : _checkFile(mappingFile!, 'Cannot upload mapping file');
    final owned = client == null;
    final web =
        client ??
        await connectToGooglePlay(ctx, serviceAccountFile: serviceAccountFile);
    try {
      return await _release(ctx, web, file, mapping);
    } finally {
      if (owned) web.close();
    }
  }

  Future<PlayUploadResult> _release(
    LaneContext ctx,
    http.Client web,
    File file,
    File? mapping,
  ) async {
    final api = PlayApi(web, packageName);
    final editId = await api.openEdit();
    try {
      ctx.logger.info('  uploading ${p.basename(binary)}');
      final bundle = await _upload(
        api,
        '${api.uploadApp}/edits/$editId/bundles?uploadType=media',
        file,
        'upload $binary',
      );
      final versionCode = _versionCode(bundle['versionCode']);

      if (mapping != null) {
        ctx.logger.info('  uploading ${p.basename(mapping.path)}');
        await _upload(
          api,
          '${api.uploadApp}/edits/$editId/apks/$versionCode/deobfuscationFiles/'
              'proguard?uploadType=media',
          mapping,
          'upload the mapping file',
        );
      }

      await api.json(
        'PUT',
        '${api.app}/edits/$editId/tracks/${Uri.encodeComponent(track.name)}',
        {
          'track': track.name,
          'releases': [
            {
              if (releaseName != null) 'name': releaseName,
              'versionCodes': ['$versionCode'],
              'status': status.name,
              if (userFraction != null) 'userFraction': userFraction,
              if (releaseNotes.isNotEmpty)
                'releaseNotes': [
                  for (final note in releaseNotes.entries)
                    {'language': note.key, 'text': note.value},
                ],
            },
          ],
        },
        'set the release on the ${track.name} track',
      );

      await api.json(
        'POST',
        '${api.app}/edits/$editId:validate',
        null,
        'validate',
      );
      await _commit(api, editId);

      return PlayUploadResult(
        versionCode: versionCode,
        track: track,
        status: status,
        editId: editId,
        sha256: bundle['sha256'] as String?,
      );
    } on Object {
      await api.discard(editId);
      rethrow;
    }
  }

  /// Commits the edit, trying once more on a conflict with another edit.
  Future<void> _commit(PlayApi api, String editId) async {
    final url = '${api.app}/edits/$editId:commit';
    try {
      await api.json('POST', url, null, 'commit the release');
    } on PlayConflict {
      await api.json('POST', url, null, 'commit the release');
    }
  }

  int _versionCode(Object? value) {
    final code = value is int ? value : int.tryParse('$value');
    if (code == null) {
      throw const ActionFailed(
        'Google Play accepted the bundle but did not return a version code.',
      );
    }
    return code;
  }

  void _validate() {
    validatePlayPackageName(packageName);
    if (p.extension(binary).toLowerCase() != '.aab') {
      throw UserError(
        'Cannot upload $binary: Google Play needs an .aab app bundle.',
        hint: 'Build one with FlutterBuild.appBundle().',
      );
    }
    final fraction = userFraction;
    if (status == PlayReleaseStatus.inProgress) {
      if (fraction == null || fraction <= 0 || fraction >= 1) {
        throw const UserError(
          'A staged rollout needs a user fraction between 0 and 1.',
          hint: 'For example userFraction: 0.1 for 10% of users.',
        );
      }
    } else if (fraction != null) {
      throw UserError(
        'A user fraction only applies to a release with status inProgress, '
        'not ${status.name}.',
      );
    }
    for (final note in releaseNotes.entries) {
      if (note.value.length > _maxNotesLength) {
        throw UserError(
          'The ${note.key} release notes are ${note.value.length} characters; '
          'Google Play allows $_maxNotesLength.',
        );
      }
    }
  }

  File _checkFile(String path, String what) {
    final file = File(path);
    if (!file.existsSync()) {
      throw UserError(
        '$what $path: the file does not exist.',
        hint: 'Check the path, or build it in an earlier step.',
      );
    }
    return file;
  }

  Future<Map<String, dynamic>> _upload(
    PlayApi api,
    String url,
    File file,
    String what,
  ) async {
    final request = http.StreamedRequest('POST', Uri.parse(url))
      ..headers['Content-Type'] = 'application/octet-stream'
      ..contentLength = file.lengthSync();
    // Stream from disk so a large bundle is never held in memory.
    unawaited(file.openRead().pipe(request.sink).catchError((Object _) {}));

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await api.web.send(request).timeout(uploadTimeout),
      ).timeout(uploadTimeout);
    } on TimeoutException {
      throw ActionFailed(
        'Uploading ${p.basename(file.path)} took longer than '
        '${uploadTimeout.inSeconds}s.',
      );
    }
    return api.decode(response, what);
  }
}
