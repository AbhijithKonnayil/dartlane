import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_flutter/src/models/pubspec_version.dart';
import 'package:dartlane_flutter/src/pubspec_file.dart';

/// Reads the `version:` from `pubspec.yaml`.
///
/// ```dart
/// final version = await ctx.run(const ReadPubspecVersion());
/// ```
class ReadPubspecVersion extends LaneAction<PubspecVersion> {
  /// Creates the action.
  const ReadPubspecVersion({this.workingDirectory});

  /// The Flutter project directory. Defaults to the current directory.
  final String? workingDirectory;

  @override
  String describe() => 'Read pubspec version';

  @override
  Future<PubspecVersion> run(LaneContext ctx) async =>
      readPubspecVersionFrom(pubspecFile(workingDirectory));

  /// Reading changes nothing, so a dry run reads for real.
  @override
  PubspecVersion dryRunResult(LaneContext ctx) =>
      readPubspecVersionFrom(pubspecFile(workingDirectory));
}
