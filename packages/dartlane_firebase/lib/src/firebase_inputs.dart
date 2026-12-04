import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';

/// Reads the text file at [path]; [what] names it in the error.
///
/// Throws a [UserError] if the file does not exist.
String readInputFile(String path, String what) {
  final file = File(path);
  if (!file.existsSync()) {
    throw UserError(
      'The $what file $path does not exist.',
      hint: 'Check the path, or write the file in an earlier step.',
    );
  }
  return file.readAsStringSync();
}

/// Reads a list from the file at [path]: one item per line or separated by
/// commas. Blank lines and lines starting with `#` are ignored.
List<String> readInputList(String path, String what) => [
  for (final line in readInputFile(path, what).split(RegExp(r'\r?\n')))
    if (!line.trim().startsWith('#'))
      for (final item in line.split(','))
        if (item.trim().isNotEmpty) item.trim(),
];

/// Throws a [UserError] if any of [emails], read from [source], is not an
/// email address.
void requireEmails(Iterable<String> emails, String source) {
  for (final email in emails) {
    if (!email.contains('@')) {
      throw UserError(
        '$source has "$email", which is not an email address.',
        hint: 'List one tester email per line.',
      );
    }
  }
}

/// The most emails the API accepts in one `batchAdd` or `batchRemove` call.
const _batchSize = 1000;

/// The inline emails and the file's, trimmed, without duplicates, checked.
///
/// Throws a [UserError] for an address without `@`, and, unless the file is
/// still to be written in a dry run, when there is no email at all.
List<String> collectEmails(
  List<String> inline,
  String? file, {
  required bool readFileIfPresent,
}) {
  final fromInline = [
    for (final e in inline)
      if (e.trim().isNotEmpty) e.trim(),
  ];
  requireEmails(fromInline, 'The tester list');
  var fromFile = const <String>[];
  // In a dry run an earlier step may not have written the file yet.
  final pending = readFileIfPresent && file != null && !File(file).existsSync();
  if (file != null && !pending) {
    fromFile = readInputList(file, 'testers');
    requireEmails(fromFile, file);
  }
  final all = {...fromInline, ...fromFile}.toList();
  if (all.isEmpty && !pending) {
    throw const UserError(
      'No tester emails were given.',
      hint: 'Pass emails, or a file with one email per line.',
    );
  }
  return all;
}

/// [emails] in chunks the API accepts, [size] at most each.
Iterable<List<String>> firebaseEmailBatches(
  List<String> emails, [
  int size = _batchSize,
]) sync* {
  for (var i = 0; i < emails.length; i += size) {
    final end = i + size;
    yield emails.sublist(i, end > emails.length ? emails.length : end);
  }
}
