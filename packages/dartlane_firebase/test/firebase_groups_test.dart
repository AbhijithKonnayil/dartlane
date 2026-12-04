import 'dart:convert';
import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_core/testing.dart';
import 'package:dartlane_firebase/dartlane_firebase.dart';
import 'package:test/test.dart';

const _host = 'https://firebaseappdistribution.googleapis.com';
const _create = 'POST $_host/v1/projects/123456/groups?groupId=qa-team';
const _join = 'POST $_host/v1/projects/123456/groups/qa-team:batchJoin';
const _delete = 'DELETE $_host/v1/projects/123456/groups/qa-team';

void main() {
  late Directory dir;
  late FakeLaneContext ctx;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('groups');
    ctx = FakeLaneContext();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  FirebaseCreateTesterGroup create({
    String project = '123456',
    String alias = 'qa-team',
    String? displayName,
    List<String> emails = const [],
    String? file,
  }) => FirebaseCreateTesterGroup(
    project: project,
    alias: alias,
    displayName: displayName,
    emails: emails,
    emailsFile: file,
    client: ctx.http,
  );

  FirebaseDeleteTesterGroup delete({
    String project = '123456',
    String alias = 'qa-team',
  }) => FirebaseDeleteTesterGroup(
    project: project,
    alias: alias,
    client: ctx.http,
  );

  Map<String, dynamic> sentBody(String key) =>
      jsonDecode(ctx.http.requests.firstWhere((r) => r.summary == key).body)
          as Map<String, dynamic>;

  group('FirebaseCreateTesterGroup', () {
    test('creates the group with its display name', () async {
      ctx.http.stub(_create, body: '{"name":"projects/123456/groups/qa-team"}');

      final result = await ctx.run(create(displayName: 'QA team'));

      expect(result.created, isTrue);
      expect(result.alias, 'qa-team');
      expect(result.name, 'projects/123456/groups/qa-team');
      expect(result.testersAdded, isEmpty);
      expect(sentBody(_create), {'displayName': 'QA team'});
      expect(ctx.http.requests, hasLength(1));
    });

    test('the display name defaults to the alias', () async {
      ctx.http.stub(_create, body: '{}');
      await ctx.run(create());
      expect(sentBody(_create), {'displayName': 'qa-team'});
    });

    test('adds inline and file testers, creating missing testers', () async {
      final file = '${dir.path}/testers.txt';
      File(file).writeAsStringSync('# qa\nd@e.f, a@b.c\n');
      ctx.http
        ..stub(_create, body: '{}')
        ..stub(_join, body: '{}');

      final result = await ctx.run(create(emails: ['a@b.c'], file: file));

      expect(result.testersAdded, ['a@b.c', 'd@e.f']);
      expect(sentBody(_join), {
        'emails': ['a@b.c', 'd@e.f'],
        'createMissingTesters': true,
      });
    });

    test('splits testers into batches of 999', () async {
      ctx.http
        ..stub(_create, body: '{}')
        ..stub(_join, body: '{}');
      final emails = [for (var i = 0; i < 1000; i++) 't$i@x.y'];

      await ctx.run(create(emails: emails));

      final joins = ctx.http.requests.where((r) => r.summary == _join);
      expect(
        joins.map((r) => (jsonDecode(r.body) as Map)['emails'] as List),
        [hasLength(999), hasLength(1)],
      );
    });

    test(
      'an existing group is an outcome, and testers are still added',
      () async {
        ctx.http
          ..stub(
            _create,
            status: 409,
            body: '{"error":{"message":"Group already exists"}}',
          )
          ..stub(_join, body: '{}');

        final result = await ctx.run(create(emails: ['a@b.c']));

        expect(result.created, isFalse);
        expect(result.testersAdded, ['a@b.c']);
        expect(ctx.http.requests.map((r) => r.summary), [_create, _join]);
      },
    );

    test('another refusal throws ActionFailed', () {
      ctx.http.stub(
        _create,
        status: 403,
        body: '{"error":{"message":"The caller does not have permission"}}',
      );
      expect(
        ctx.run(create()),
        throwsA(
          isA<ActionFailed>().having(
            (e) => e.message,
            'message',
            contains('does not have permission'),
          ),
        ),
      );
    });

    test('a failure adding testers throws', () {
      ctx.http
        ..stub(_create, body: '{}')
        ..stub(_join, status: 400, body: '{"error":{"message":"bad email"}}');
      expect(
        ctx.run(create(emails: ['a@b.c'])),
        throwsA(isA<ActionFailed>()),
      );
    });

    test('bad inputs fail before anything is sent', () async {
      final bad = [
        create(project: 'abc'),
        create(alias: 'QA Team'),
        create(alias: '1qa'),
        create(alias: 'qa-'),
        create(emails: ['nope']),
        create(file: '${dir.path}/none.txt'),
      ];
      for (final a in bad) {
        await expectLater(ctx.run(a), throwsA(isA<UserError>()));
      }
      expect(ctx.http.requests, isEmpty);
    });

    test('dry run sends nothing and still checks the inputs', () async {
      final dry = FakeLaneContext(dryRun: true);
      final result = await dry.run(
        const FirebaseCreateTesterGroup(
          project: '123456',
          alias: 'qa-team',
          emails: ['a@b.c'],
        ),
      );
      expect(dry.http.requests, isEmpty);
      expect(result.created, isTrue);
      expect(result.testersAdded, ['a@b.c']);
      expect(
        dry.dryRunSteps.single,
        'Create tester group qa-team in Firebase project 123456',
      );
      expect(
        dry.run(
          const FirebaseCreateTesterGroup(project: '123456', alias: 'Bad'),
        ),
        throwsA(isA<UserError>()),
      );
    });
  });

  group('FirebaseDeleteTesterGroup', () {
    test('deletes the group', () async {
      ctx.http.stub(_delete, body: '{}');
      final result = await ctx.run(delete());
      expect(result.deleted, isTrue);
      expect(ctx.http.requests.single.body, isEmpty);
    });

    test('a missing group is an outcome', () async {
      ctx.http.stub(
        _delete,
        status: 404,
        body: '{"error":{"message":"Group not found"}}',
      );
      final result = await ctx.run(delete());
      expect(result.deleted, isFalse);
    });

    test('another refusal throws ActionFailed', () {
      ctx.http.stub(
        _delete,
        status: 403,
        body: '{"error":{"message":"The caller does not have permission"}}',
      );
      expect(ctx.run(delete()), throwsA(isA<ActionFailed>()));
    });

    test('bad inputs fail before anything is sent', () async {
      await expectLater(
        ctx.run(delete(alias: 'No_Good')),
        throwsA(isA<UserError>()),
      );
      await expectLater(
        ctx.run(delete(project: 'x')),
        throwsA(isA<UserError>()),
      );
      expect(ctx.http.requests, isEmpty);
    });

    test('dry run sends nothing', () async {
      final dry = FakeLaneContext(dryRun: true);
      final result = await dry.run(
        const FirebaseDeleteTesterGroup(project: '123456', alias: 'qa-team'),
      );
      expect(dry.http.requests, isEmpty);
      expect(result.deleted, isTrue);
      expect(
        dry.dryRunSteps.single,
        'Delete tester group qa-team from Firebase project 123456',
      );
    });
  });
}
