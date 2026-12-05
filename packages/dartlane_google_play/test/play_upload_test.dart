import 'dart:convert';
import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_core/testing.dart';
import 'package:dartlane_google_play/dartlane_google_play.dart';
import 'package:test/test.dart';

const _pkg = 'com.example.app';
const _api = 'https://androidpublisher.googleapis.com';
const _app = '$_api/androidpublisher/v3/applications/$_pkg';
const _up = '$_api/upload/androidpublisher/v3/applications/$_pkg';
const _edit = '$_app/edits/e1';

void main() {
  late Directory dir;
  late String aab;
  late FakeLaneContext ctx;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('play');
    aab = '${dir.path}/app-release.aab';
    File(aab).writeAsStringSync('bundle');
    ctx = FakeLaneContext();
    ctx.http
      ..stub('POST $_app/edits', body: '{"id":"e1"}')
      ..stub(
        'POST $_up/edits/e1/bundles?uploadType=media',
        body: '{"versionCode":45,"sha256":"abc"}',
      )
      ..stub('PUT $_edit/tracks/internal', body: '{}')
      ..stub('POST $_edit:validate', body: '{}')
      ..stub('POST $_edit:commit', body: '{"id":"e1"}')
      ..stub('DELETE $_edit');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  PlayUpload action({
    PlayTrack track = PlayTrack.internal,
    PlayReleaseStatus status = PlayReleaseStatus.completed,
    double? fraction,
    Map<String, String> notes = const {},
    String? mapping,
    String package = _pkg,
    String? file,
  }) => PlayUpload(
    file ?? aab,
    packageName: package,
    track: track,
    status: status,
    userFraction: fraction,
    releaseNotes: notes,
    mappingFile: mapping,
    client: ctx.http,
  );

  test(
    'opens an edit, uploads, sets the track, validates and commits',
    () async {
      final result = await ctx.run(action(notes: {'en-US': 'Fixes login'}));

      expect(result.versionCode, 45);
      expect(result.sha256, 'abc');
      expect(result.editId, 'e1');
      expect(result.track, PlayTrack.internal);

      final requests = ctx.http.requests;
      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'POST /androidpublisher/v3/applications/$_pkg/edits',
        'POST /upload/androidpublisher/v3/applications/$_pkg/edits/e1/bundles',
        'PUT /androidpublisher/v3/applications/$_pkg/edits/e1/tracks/internal',
        'POST /androidpublisher/v3/applications/$_pkg/edits/e1:validate',
        'POST /androidpublisher/v3/applications/$_pkg/edits/e1:commit',
      ]);
      expect(requests[1].body, 'bundle');
      expect(requests[1].headers['Content-Type'], 'application/octet-stream');
      expect(jsonDecode(requests[2].body), {
        'track': 'internal',
        'releases': [
          {
            'versionCodes': ['45'],
            'status': 'completed',
            'releaseNotes': [
              {'language': 'en-US', 'text': 'Fixes login'},
            ],
          },
        ],
      });
    },
  );

  test(
    'shows the upload progress, for the bundle and the mapping file',
    () async {
      final mapping = '${dir.path}/mapping.txt';
      File(mapping).writeAsStringSync('map');
      ctx.http.stub(
        'POST $_up/edits/e1/apks/45/deobfuscationFiles/proguard?uploadType=media',
        body: '{}',
      );

      await ctx.run(action(mapping: mapping));

      final lines = ctx.logger.lines;
      expect(lines, contains('  uploading app-release.aab'));
      expect(lines, contains(startsWith('  uploading app-release.aab (100%')));
      expect(lines, contains('  uploaded app-release.aab'));
      expect(lines, contains('  uploaded mapping.txt'));
    },
  );

  test('a refused upload ends the progress as failed', () async {
    ctx.http.stub(
      'POST $_up/edits/e1/bundles?uploadType=media',
      status: 400,
      body: '{"error":{"message":"bad bundle"}}',
    );

    await expectLater(ctx.run(action()), throwsA(isA<ActionFailed>()));

    expect(ctx.logger.lines, contains('  uploading app-release.aab'));
    expect(
      ctx.logger.lines,
      contains(endsWith('upload of app-release.aab failed')),
    );
    expect(ctx.logger.lines, isNot(contains('  uploaded app-release.aab')));
  });

  test('staged rollout sends the user fraction', () async {
    ctx.http.stub('PUT $_app/edits/e1/tracks/production', body: '{}');
    await ctx.run(
      action(
        track: PlayTrack.production,
        status: PlayReleaseStatus.inProgress,
        fraction: 0.1,
      ),
    );
    final release = (jsonDecode(ctx.http.requests[2].body) as Map)['releases'];
    expect((release as List).single, containsPair('userFraction', 0.1));
    expect(release.single, containsPair('status', 'inProgress'));
  });

  test('uploads the mapping file for the new version code', () async {
    final mapping = '${dir.path}/mapping.txt';
    File(mapping).writeAsStringSync('map');
    ctx.http.stub(
      'POST $_up/edits/e1/apks/45/deobfuscationFiles/proguard?uploadType=media',
      body: '{}',
    );

    await ctx.run(action(mapping: mapping));

    final upload = ctx.http.requests[2];
    expect(upload.url.path, contains('/apks/45/deobfuscationFiles/proguard'));
    expect(upload.body, 'map');
  });

  test('a custom track name is used and encoded', () async {
    ctx.http.stub('PUT $_edit/tracks/my%20testers', body: '{}');
    final result = await ctx.run(
      action(track: const PlayTrack.custom('my testers')),
    );
    expect(result.track.name, 'my testers');
  });

  test('a failure after opening the edit deletes the edit', () async {
    ctx.http.stub(
      'PUT $_edit/tracks/internal',
      status: 400,
      body: '{"error":{"message":"bad release"}}',
    );

    await expectLater(
      ctx.run(action()),
      throwsA(
        isA<ActionFailed>().having(
          (e) => e.message,
          'message',
          contains('bad release'),
        ),
      ),
    );
    expect(ctx.http.requests.last.method, 'DELETE');
  });

  test('a 403 points at Play Console permissions', () {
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

  test('a draft app error explains the draft status', () {
    ctx.http.stub(
      'POST $_edit:commit',
      status: 400,
      body:
          '{"error":{"message":"Only releases with status draft may be '
          'created on draft app."}}',
    );
    expect(
      ctx.run(action()),
      throwsA(
        isA<ActionFailed>().having(
          (e) => e.message,
          'message',
          contains('status draft'),
        ),
      ),
    );
  });

  test('a commit conflict is retried once', () async {
    ctx.http.stub('POST $_edit:commit', status: 409, body: '{}');
    await expectLater(ctx.run(action()), throwsA(isA<ActionFailed>()));
    final commits = ctx.http.requests.where(
      (r) => r.url.path.endsWith(':commit'),
    );
    expect(commits, hasLength(2));
  });

  test('bad inputs fail before anything is sent', () async {
    final bad = [
      action(package: 'nope'),
      action(file: '${dir.path}/app.apk'),
      action(file: '${dir.path}/none.aab'),
      action(status: PlayReleaseStatus.inProgress),
      action(status: PlayReleaseStatus.inProgress, fraction: 1),
      action(fraction: 0.5),
      action(notes: {'en-US': 'x' * 501}),
      action(mapping: '${dir.path}/none.txt'),
    ];
    for (final a in bad) {
      await expectLater(ctx.run(a), throwsA(isA<UserError>()));
    }
    expect(ctx.http.requests, isEmpty);
  });

  test('dry run sends nothing and does not need the file', () async {
    final dry = FakeLaneContext(dryRun: true);
    final result = await dry.run(
      PlayUpload('${dir.path}/later.aab', packageName: _pkg),
    );
    expect(dry.http.requests, isEmpty);
    expect(result.editId, 'dry-run');
    expect(
      dry.dryRunSteps.single,
      'Upload ${dir.path}/later.aab to Google Play $_pkg (internal)',
    );
  });

  test('a dry run still rejects a bad package name', () {
    final dry = FakeLaneContext(dryRun: true);
    expect(
      dry.run(const PlayUpload('a.aab', packageName: 'nope')),
      throwsA(isA<UserError>()),
    );
  });
}
