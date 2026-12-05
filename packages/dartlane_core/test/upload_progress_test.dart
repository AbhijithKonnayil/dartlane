import 'dart:typed_data';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_core/testing.dart';
import 'package:test/test.dart';

const int _mb = 1024 * 1024;

Stream<List<int>> _chunks(int count, int size) async* {
  for (var i = 0; i < count; i++) {
    yield Uint8List(size);
  }
}

void main() {
  late FakeLaneLogger logger;

  setUp(() => logger = FakeLaneLogger());

  test('on CI it prints the first chunk, then every 25%, then done', () async {
    final progress = UploadProgress(logger, name: 'app.aab', total: 10 * _mb);

    await progress.track(_chunks(10, _mb)).drain<void>();
    progress.complete();

    expect(logger.lines, [
      '  uploading app.aab',
      '  uploading app.aab (10%, 1.0 MB of 10.0 MB)',
      '  uploading app.aab (40%, 4.0 MB of 10.0 MB)',
      '  uploading app.aab (70%, 7.0 MB of 10.0 MB)',
      '  uploading app.aab (100%, 10.0 MB of 10.0 MB)',
      '  uploaded app.aab',
    ]);
  });

  test('always reports 100%, once', () async {
    final progress = UploadProgress(logger, name: 'a', total: 100);
    await progress.track(_chunks(4, 25)).drain<void>();
    expect(logger.lines.where((l) => l.contains('(100%')), hasLength(1));
  });

  test('the bytes pass through unchanged', () async {
    final progress = UploadProgress(logger, name: 'a', total: 6);
    final out = await progress
        .track(
          Stream.fromIterable([
            [1, 2],
            [3, 4, 5, 6],
          ]),
        )
        .expand((c) => c)
        .toList();
    expect(out, [1, 2, 3, 4, 5, 6]);
  });

  test('an empty file is reported as done', () async {
    final progress = UploadProgress(logger, name: 'a', total: 0);
    await progress.track(Stream.fromIterable([<int>[]])).drain<void>();
    expect(logger.lines.last, '  uploading a (100%, 0.0 MB of 0.0 MB)');
  });

  test('fail ends with a failed line', () async {
    UploadProgress(logger, name: 'app.aab', total: 10).fail();
    expect(logger.lines, [
      '  uploading app.aab',
      'error:   upload of app.aab failed',
    ]);
  });

  test('a secret that shows up in the name is masked', () async {
    logger.mask('hunter2');
    UploadProgress(logger, name: 'hunter2.aab', total: 1).complete();
    expect(logger.lines.join(), isNot(contains('hunter2')));
  });
}
