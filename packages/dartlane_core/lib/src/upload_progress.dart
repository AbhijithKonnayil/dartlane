import 'dart:async';

import 'package:dartlane_core/src/lane_logger.dart';

/// Shows how much of a file has been sent, for an upload of [total] bytes.
///
/// ```dart
/// final progress = UploadProgress(ctx.logger, name: 'app.aab', total: length);
/// try {
///   await send(progress.track(file.openRead()));
///   progress.complete();
/// } on Object {
///   progress.fail();
///   rethrow;
/// }
/// ```
///
/// On a terminal it is one animated line that is rewritten on every percent.
/// When the logger is not interactive (CI, no terminal) it prints a plain line
/// every 25%, so a log stays short.
///
/// The messages look like `uploading app.aab (42%, 18.3 MB of 43.5 MB)`, then
/// `uploaded app.aab`, or `upload of app.aab failed`. Nothing is read or held
/// in memory beyond the chunk that is passing through.
class UploadProgress {
  /// Starts showing progress for the upload of [name], [total] bytes long.
  UploadProgress(LaneLogger logger, {required this.name, required this.total})
    : _progress = logger.progress('  uploading $name'),
      _step = logger.interactive ? 1 : 25;

  /// The file name shown in the messages.
  final String name;

  /// The number of bytes that will be sent.
  final int total;

  final LaneLoggerProgress _progress;
  final int _step;
  int _sent = 0;
  late int _shown = -_step;

  /// [bytes], passed through unchanged, counting what flows by.
  Stream<List<int>> track(Stream<List<int>> bytes) => bytes.map((chunk) {
    _sent += chunk.length;
    final percent = total == 0 ? 100 : _sent * 100 ~/ total;
    if (percent - _shown >= _step || percent == 100 && _shown != 100) {
      _shown = percent;
      _progress.update(
        '  uploading $name ($percent%, ${_mb(_sent)} of ${_mb(total)})',
      );
    }
    return chunk;
  });

  /// Ends the progress as done.
  void complete() => _progress.complete('  uploaded $name');

  /// Ends the progress as failed.
  void fail() => _progress.fail('  upload of $name failed');

  static String _mb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
