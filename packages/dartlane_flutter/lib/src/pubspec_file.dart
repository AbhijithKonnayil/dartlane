import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_flutter/src/models/pubspec_version.dart';
import 'package:path/path.dart' as p;

/// Matches the `version:` line: prefix, version text, trailing comment.
final pubspecVersionLine = RegExp(
  r'^(version:[ \t]*)([^\s#]+)([ \t]*(?:#.*)?)$',
  multiLine: true,
);

/// The `pubspec.yaml` in [workingDirectory], or the current directory.
File pubspecFile(String? workingDirectory) =>
    File(p.join(workingDirectory ?? '.', 'pubspec.yaml'));

/// The version in [file].
///
/// Throws a `UserError` if the file or its `version:` line is missing or
/// invalid.
PubspecVersion readPubspecVersionFrom(File file) {
  if (!file.existsSync()) {
    throw UserError(
      'No pubspec.yaml at ${file.path}.',
      hint: 'Run the lane from the Flutter project, or set workingDirectory.',
    );
  }
  final match = pubspecVersionLine.firstMatch(file.readAsStringSync());
  if (match == null) {
    throw UserError(
      '${file.path} has no version: line.',
      hint: 'Add one, for example "version: 1.0.0+1".',
    );
  }
  try {
    return PubspecVersion.parse(match.group(2)!);
  } on FormatException catch (e) {
    throw UserError('${file.path}: ${e.message}');
  }
}
