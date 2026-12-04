import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_google_play/src/actions/play_track_versions.dart';
import 'package:dartlane_google_play/src/actions/play_upload.dart';
import 'package:dartlane_google_play/src/models/play_release_status.dart';
import 'package:dartlane_google_play/src/models/play_track.dart';

/// Ready-made lanes for Google Play, to spread into the `lanes` map.
///
/// ```dart
/// dartlane(args, lanes: {...playLanes(), 'beta': Lane(...)});
/// ```
///
/// `play_upload` runs [PlayUpload]:
///
/// ```text
/// dartlane run play_upload --package=com.example.app --file=app.aab \
///   --track=internal --release-notes="Fixes login"
/// ```
///
/// `play_version` runs [PlayTrackVersions] and prints the latest version code
/// on one track:
///
/// ```text
/// dartlane run play_version --package=com.example.app --track=production
/// ```
///
/// `--package` is required. Optional: `--track` (default `production`) and
/// `--service-account`.
///
/// For `play_upload`, `--package` and `--file` are required. Optional:
/// `--track` (default
/// `internal`), `--status` (`draft`, `inProgress`, `halted` or `completed`,
/// default `completed`), `--user-fraction`, `--release-name`,
/// `--release-notes`, `--language` (default `en-US`), `--release-notes-file`,
/// `--mapping-file` and `--service-account`.
Map<String, Lane> playLanes() => {
  'play_version': Lane(
    'Show the latest version code on a Google Play track (--package, --track)',
    (ctx) async {
      final args = ctx.args..expectOnly(_versionOptions);
      final result = await ctx.run(
        PlayTrackVersions(
          packageName: args.requireString('package'),
          track: PlayTrack.parse(args.string('track') ?? 'production'),
          serviceAccountFile: args.string('service-account'),
        ),
      );
      if (ctx.dryRun) return;
      final code = result.latestVersionCode;
      ctx.logger.success(
        code == null
            ? 'No release on ${result.track} yet'
            : 'Latest version code on ${result.track}: $code '
                  '(${result.latestRelease!.status})',
      );
    },
  ),
  'play_upload': Lane(
    'Upload an app bundle to Google Play (--package, --file, --track, ...)',
    (ctx) async {
      final args = ctx.args..expectOnly(_uploadOptions);
      final notes = args.string('release-notes');
      final notesFile = args.string('release-notes-file');
      if (notes != null && notesFile != null) {
        throw const UserError(
          'Both --release-notes and --release-notes-file were given.',
          hint: 'Use one of them.',
        );
      }
      final text = notesFile == null ? notes : _readNotes(notesFile);
      final language = args.string('language') ?? 'en-US';

      final fraction = args.string('user-fraction');
      final result = await ctx.run(
        PlayUpload(
          args.requireString('file'),
          packageName: args.requireString('package'),
          track: PlayTrack.parse(args.string('track') ?? 'internal'),
          status: _status(args.string('status')),
          userFraction: fraction == null ? null : _fraction(fraction),
          releaseName: args.string('release-name'),
          releaseNotes: text == null || text.isEmpty ? {} : {language: text},
          mappingFile: args.string('mapping-file'),
          serviceAccountFile: args.string('service-account'),
        ),
      );
      ctx.logger.success(
        '${ctx.dryRun ? 'Would release' : 'Released'} version code '
        '${result.versionCode} on ${result.track}',
      );
    },
  ),
};

PlayReleaseStatus _status(String? value) {
  final names = PlayReleaseStatus.values.map((s) => s.name).join(', ');
  if (value == null) return PlayReleaseStatus.completed;
  for (final status in PlayReleaseStatus.values) {
    if (status.name == value) return status;
  }
  throw UserError(
    'Unknown --status "$value".',
    hint: 'Use one of: $names.',
  );
}

double _fraction(String value) =>
    double.tryParse(value) ??
    (throw UserError(
      '--user-fraction "$value" is not a number.',
      hint: 'Use a value between 0 and 1, such as 0.1.',
    ));

const _versionOptions = ['package', 'track', 'service-account'];

const _uploadOptions = [
  'package',
  'file',
  'track',
  'status',
  'user-fraction',
  'release-name',
  'release-notes',
  'language',
  'release-notes-file',
  'mapping-file',
  'service-account',
];

String _readNotes(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw UserError(
      'The release notes file $path does not exist.',
      hint: 'Check the path, or write the file in an earlier step.',
    );
  }
  return file.readAsStringSync().trim();
}
