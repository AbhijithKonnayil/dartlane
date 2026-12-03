import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_core/testing.dart';
import 'package:dartlane_google_play/dartlane_google_play.dart';
import 'package:test/test.dart';

void main() {
  final lane = playLanes()['play_upload']!;

  test('needs --package and --file', () {
    expect(
      lane.run(FakeLaneContext(args: ['--file=app.aab'])),
      throwsA(isA<UserError>()),
    );
    expect(
      lane.run(FakeLaneContext(args: ['--package=com.example.app'])),
      throwsA(isA<UserError>()),
    );
  });

  test('rejects a misspelled option and a bad status', () {
    const base = ['--package=com.example.app', '--file=a.aab'];
    expect(
      lane.run(FakeLaneContext(args: [...base, '--tracks=beta'])),
      throwsA(isA<UserError>()),
    );
    expect(
      lane.run(FakeLaneContext(args: [...base, '--status=live'])),
      throwsA(isA<UserError>()),
    );
  });

  test('describes the upload in a dry run', () async {
    final ctx = FakeLaneContext(
      dryRun: true,
      args: [
        '--package=com.example.app',
        '--file=app.aab',
        '--track=beta',
        '--release-notes=Hi',
      ],
    );

    await lane.run(ctx);

    expect(
      ctx.dryRunSteps.single,
      'Upload app.aab to Google Play com.example.app (beta)',
    );
  });

  group('play_version', () {
    final version = playLanes()['play_version']!;

    test('needs --package and rejects a misspelled option', () {
      expect(version.run(FakeLaneContext()), throwsA(isA<UserError>()));
      expect(
        version.run(
          FakeLaneContext(args: ['--package=com.example.app', '--tracks=x']),
        ),
        throwsA(isA<UserError>()),
      );
    });

    test('reads the production track by default in a dry run', () async {
      final ctx = FakeLaneContext(
        dryRun: true,
        args: ['--package=com.example.app'],
      );
      await version.run(ctx);
      expect(
        ctx.dryRunSteps.single,
        'Read production releases of com.example.app on Google Play',
      );
    });
  });
}
