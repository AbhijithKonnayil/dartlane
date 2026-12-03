import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_core/testing.dart';
import 'package:dartlane_google_play/dartlane_google_play.dart';
import 'package:test/test.dart';

const _pkg = 'com.example.app';
const _app =
    'https://androidpublisher.googleapis.com'
    '/androidpublisher/v3/applications/$_pkg';
const _edit = '$_app/edits/e1';

void main() {
  late FakeLaneContext ctx;

  setUp(() {
    ctx = FakeLaneContext();
    ctx.http
      ..stub('POST $_app/edits', body: '{"id":"e1"}')
      ..stub('DELETE $_edit');
  });

  PlayTrackVersions action({PlayTrack track = PlayTrack.production}) =>
      PlayTrackVersions(packageName: _pkg, track: track, client: ctx.http);

  test('reads the track and deletes the edit without committing', () async {
    ctx.http.stub(
      'GET $_edit/tracks/production',
      body:
          '{"track":"production","releases":['
          '{"name":"1.2.0","versionCodes":["40","41"],"status":"completed"},'
          '{"name":"1.3.0","versionCodes":["45"],"status":"inProgress",'
          '"userFraction":0.1}]}',
    );

    final result = await ctx.run(action());

    expect(result.latestVersionCode, 45);
    expect(result.latestRelease!.name, '1.3.0');
    expect(result.latestRelease!.status, 'inProgress');
    expect(result.latestRelease!.userFraction, 0.1);
    expect(result.releases.first.versionCodes, [40, 41]);
    expect(ctx.http.requests.map((r) => r.method), ['POST', 'GET', 'DELETE']);
    expect(ctx.http.requests[1].body, isEmpty);
    expect(ctx.http.requests[1].headers, isNot(contains('Content-Type')));
  });

  test('a track with no release gives an empty result', () async {
    ctx.http.stub(
      'GET $_edit/tracks/beta',
      status: 404,
      body: '{"error":{"message":"Track not found"}}',
    );
    final result = await ctx.run(action(track: PlayTrack.beta));
    expect(result.releases, isEmpty);
    expect(result.latestVersionCode, isNull);
    expect(ctx.http.requests.last.method, 'DELETE');
  });

  test('a track answered without releases is empty too', () async {
    ctx.http.stub(
      'GET $_edit/tracks/production',
      body: '{"track":"production"}',
    );
    expect((await ctx.run(action())).latestVersionCode, isNull);
  });

  test('a 403 on opening the edit points at permissions', () {
    ctx.http.stub(
      'POST $_app/edits',
      status: 403,
      body: '{"error":{"message":"The caller does not have permission"}}',
    );
    expect(
      ctx.run(action()),
      throwsA(
        isA<ActionFailed>().having(
          (e) => e.message,
          'message',
          contains('Users and permissions'),
        ),
      ),
    );
  });

  test(
    'another failure reading the track is not hidden, edit is deleted',
    () async {
      ctx.http.stub(
        'GET $_edit/tracks/production',
        status: 500,
        body: '{"error":{"message":"boom"}}',
      );
      await expectLater(ctx.run(action()), throwsA(isA<ActionFailed>()));
      expect(ctx.http.requests.last.method, 'DELETE');
    },
  );

  test('a bad package name fails before anything is sent', () async {
    await expectLater(
      ctx.run(PlayTrackVersions(packageName: 'nope', client: ctx.http)),
      throwsA(isA<UserError>()),
    );
    expect(ctx.http.requests, isEmpty);
  });

  test('dry run sends nothing', () async {
    final dry = FakeLaneContext(dryRun: true);
    final result = await dry.run(const PlayTrackVersions(packageName: _pkg));
    expect(dry.http.requests, isEmpty);
    expect(result.releases, isEmpty);
    expect(
      dry.dryRunSteps.single,
      'Read production releases of $_pkg on Google Play',
    );
  });
}
