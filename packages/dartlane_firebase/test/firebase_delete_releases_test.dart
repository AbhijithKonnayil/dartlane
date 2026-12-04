import 'dart:convert';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_core/testing.dart';
import 'package:dartlane_firebase/dartlane_firebase.dart';
import 'package:test/test.dart';

const _app = '1:123456:android:abc';
const _appName = 'projects/123456/apps/$_app';
const _host = 'https://firebaseappdistribution.googleapis.com';
const _list = 'GET $_host/v1/$_appName/releases?pageSize=100';
const _delete = 'POST $_host/v1/$_appName/releases:batchDelete';

String _release(String id, String time) =>
    '{"name":"$_appName/releases/$id","createTime":"$time"}';

void main() {
  late FakeLaneContext ctx;

  setUp(() => ctx = FakeLaneContext());

  FirebaseDeleteReleases action({
    String app = _app,
    int? keep,
    List<String> releases = const [],
  }) => FirebaseDeleteReleases(
    app: app,
    keepNewest: keep,
    releases: releases,
    client: ctx.http,
  );

  List<String> deletedNames() => [
    for (final r in ctx.http.requests.where((r) => r.summary == _delete))
      for (final n
          in (jsonDecode(r.body) as Map<String, dynamic>)['names'] as List)
        n as String,
  ];

  group('keepNewest', () {
    test('keeps the newest N and deletes the rest', () async {
      ctx.http
        ..stub(
          _list,
          body:
              '{"releases":[${_release('r5', '2026-05-01T00:00:00Z')},'
              '${_release('r4', '2026-04-01T00:00:00Z')},'
              '${_release('r3', '2026-03-01T00:00:00Z')},'
              '${_release('r2', '2026-02-01T00:00:00Z')}]}',
        )
        ..stub(_delete, body: '{}');

      final result = await ctx.run(action(keep: 2));

      expect(result.deleted, [
        '$_appName/releases/r3',
        '$_appName/releases/r2',
      ]);
      expect(deletedNames(), result.deleted);
    });

    test('does not trust the order Firebase answers in', () async {
      ctx.http
        ..stub(
          _list,
          body:
              '{"releases":[${_release('old', '2026-01-01T00:00:00Z')},'
              '${_release('new', '2026-06-01T00:00:00Z')}]}',
        )
        ..stub(_delete, body: '{}');

      final result = await ctx.run(action(keep: 1));

      expect(result.deleted, ['$_appName/releases/old']);
    });

    test('follows pages', () async {
      ctx.http
        ..stub(
          _list,
          body:
              '{"releases":[${_release('r3', '2026-03-01T00:00:00Z')}],'
              '"nextPageToken":"t 2"}',
        )
        ..stub(
          '$_list&pageToken=t+2',
          body: '{"releases":[${_release('r1', '2026-01-01T00:00:00Z')}]}',
        )
        ..stub(_delete, body: '{}');

      final result = await ctx.run(action(keep: 1));

      expect(result.deleted, ['$_appName/releases/r1']);
    });

    test('deletes in batches of 100', () async {
      final releases = [
        for (var i = 0; i < 101; i++) _release('r$i', '2026-01-01T00:00:00Z'),
      ];
      // 101 on one page is more than Firebase returns; the point is the batch.
      ctx.http
        ..stub(_list, body: '{"releases":[${releases.join(',')}]}')
        ..stub(_delete, body: '{}');

      final result = await ctx.run(action(keep: 1));

      expect(result.deleted, hasLength(100));
      expect(
        ctx.http.requests.where((r) => r.summary == _delete),
        hasLength(1),
      );
    });

    test('nothing beyond the newest N sends no delete', () async {
      ctx.http.stub(
        _list,
        body: '{"releases":[${_release('r1', '2026-01-01T00:00:00Z')}]}',
      );
      final result = await ctx.run(action(keep: 5));
      expect(result.deleted, isEmpty);
      expect(ctx.http.requests.map((r) => r.method), ['GET']);
    });

    test('plan lists what would go and deletes nothing', () async {
      ctx.http.stub(
        _list,
        body:
            '{"releases":[${_release('r2', '2026-02-01T00:00:00Z')},'
            '${_release('r1', '2026-01-01T00:00:00Z')}]}',
      );
      final planned = await action(keep: 1).plan(ctx);
      expect(planned, ['$_appName/releases/r1']);
      expect(ctx.http.requests.map((r) => r.method), ['GET']);
    });
  });

  group('named releases', () {
    test('accepts ids and full names, without a lookup', () async {
      ctx.http.stub(_delete, body: '{}');

      final result = await ctx.run(
        action(releases: ['r1', '$_appName/releases/r2', ' r1 ']),
      );

      expect(result.deleted, [
        '$_appName/releases/r1',
        '$_appName/releases/r2',
      ]);
      expect(ctx.http.requests.map((r) => r.method), ['POST']);
    });

    test(
      'a release of another app is rejected before anything is sent',
      () async {
        await expectLater(
          ctx.run(
            action(
              releases: ['projects/123456/apps/1:123456:ios:zzz/releases/r'],
            ),
          ),
          throwsA(isA<UserError>()),
        );
        expect(ctx.http.requests, isEmpty);
      },
    );

    test('a refused delete throws ActionFailed', () {
      ctx.http.stub(
        _delete,
        status: 404,
        body: '{"error":{"message":"release not found"}}',
      );
      expect(
        ctx.run(action(releases: ['nope'])),
        throwsA(
          isA<ActionFailed>().having(
            (e) => e.message,
            'message',
            contains('release not found'),
          ),
        ),
      );
    });
  });

  group('selection is explicit', () {
    test('no selection, both, or keepNewest below 1 are UserErrors', () async {
      final bad = [
        action(),
        action(keep: 1, releases: ['r1']),
        action(keep: 0),
        action(keep: -3),
        action(app: 'nope', keep: 1),
        action(releases: ['a/b']),
        action(releases: ['   ']),
      ];
      for (final a in bad) {
        await expectLater(ctx.run(a), throwsA(isA<UserError>()));
      }
      expect(ctx.http.requests, isEmpty);
    });
  });

  group('dry run', () {
    test('lists named releases and sends nothing', () async {
      final dry = FakeLaneContext(dryRun: true);
      final result = await dry.run(
        const FirebaseDeleteReleases(app: _app, releases: ['r1', 'r2']),
      );
      expect(dry.http.requests, isEmpty);
      expect(result.deleted, [
        '$_appName/releases/r1',
        '$_appName/releases/r2',
      ]);
      expect(
        dry.dryRunSteps.single,
        'Delete 2 Firebase release(s) of $_app: r1, r2',
      );
    });

    test('keepNewest is described and sends nothing', () async {
      final dry = FakeLaneContext(dryRun: true);
      final result = await dry.run(
        const FirebaseDeleteReleases(app: _app, keepNewest: 20),
      );
      expect(dry.http.requests, isEmpty);
      expect(result.deleted, isEmpty);
      expect(
        dry.dryRunSteps.single,
        'Delete all but the newest 20 Firebase release(s) of $_app',
      );
    });

    test('still rejects a missing selection', () {
      final dry = FakeLaneContext(dryRun: true);
      expect(
        dry.run(const FirebaseDeleteReleases(app: _app)),
        throwsA(isA<UserError>()),
      );
    });

    test('plan works in a dry run, because it only reads', () async {
      final dry = FakeLaneContext(dryRun: true);
      dry.http.stub(
        _list,
        body:
            '{"releases":[${_release('r2', '2026-02-01T00:00:00Z')},'
            '${_release('r1', '2026-01-01T00:00:00Z')}]}',
      );
      final planned = await FirebaseDeleteReleases(
        app: _app,
        keepNewest: 1,
        client: dry.http,
      ).plan(dry);
      expect(planned, ['$_appName/releases/r1']);
    });
  });
}
