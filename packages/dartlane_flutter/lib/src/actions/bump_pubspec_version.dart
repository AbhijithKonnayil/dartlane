import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_flutter/src/models/pubspec_version.dart';
import 'package:dartlane_flutter/src/models/version_bump.dart';
import 'package:dartlane_flutter/src/pubspec_file.dart';

/// Bumps the `version:` in `pubspec.yaml` and returns the new version.
///
/// Only the version text on that line changes. The rest of the file, comments
/// included, and any comment after the version, are left as they were.
///
/// ```dart
/// final next = await ctx.run(const BumpPubspecVersion(VersionBump.patch));
/// ```
///
/// Throws a `UserError` if the file or the `version:` line is missing or
/// invalid. In a dry run the file is not written, and the result is the version
/// it would have.
class BumpPubspecVersion extends LaneAction<PubspecVersion> {
  /// Creates the action.
  const BumpPubspecVersion(this.bump, {this.workingDirectory});

  /// Which part to increase.
  final VersionBump bump;

  /// The Flutter project directory. Defaults to the current directory.
  final String? workingDirectory;

  @override
  String describe() => 'Bump pubspec version (${bump.name})';

  @override
  Future<PubspecVersion> run(LaneContext ctx) async {
    final file = pubspecFile(workingDirectory);
    final next = readPubspecVersionFrom(file).bump(bump);
    file.writeAsStringSync(
      file.readAsStringSync().replaceFirstMapped(
        pubspecVersionLine,
        (m) => '${m.group(1)}$next${m.group(3)}',
      ),
    );
    ctx.logger.info('  version -> $next');
    return next;
  }

  @override
  PubspecVersion dryRunResult(LaneContext ctx) =>
      readPubspecVersionFrom(pubspecFile(workingDirectory)).bump(bump);
}
