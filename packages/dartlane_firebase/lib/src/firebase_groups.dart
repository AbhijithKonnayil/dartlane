import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_firebase/src/firebase_api.dart';
import 'package:dartlane_firebase/src/firebase_credentials.dart';
import 'package:dartlane_firebase/src/firebase_inputs.dart';
import 'package:http/http.dart' as http;

/// The most emails the API accepts in one `batchJoin` call.
const _joinBatchSize = 999;

/// A group alias is a lower case DNS label: letters, digits and hyphens,
/// starting with a letter and ending with a letter or digit, 63 characters at
/// most.
final _alias = RegExp(r'^[a-z]([a-z0-9-]{0,61}[a-z0-9])?$');

String _checkAlias(String alias) {
  if (!_alias.hasMatch(alias)) {
    throw UserError(
      'Invalid tester group alias "$alias".',
      hint:
          'Use lower case letters, digits and hyphens, starting with a '
          'letter, such as qa-team (63 characters at most).',
    );
  }
  return alias;
}

/// What [FirebaseCreateTesterGroup] did.
class FirebaseCreateTesterGroupResult {
  /// Creates a result.
  const FirebaseCreateTesterGroupResult({
    required this.alias,
    required this.name,
    required this.created,
    this.testersAdded = const [],
  });

  /// The group alias, as used in `FirebaseDistribute(groups: [...])`.
  final String alias;

  /// The full resource name, `projects/<number>/groups/<alias>`.
  final String name;

  /// Whether the group was created now. False if it already existed.
  final bool created;

  /// The emails that were added to the group.
  final List<String> testersAdded;
}

/// Creates a tester group in a Firebase project, optionally with testers.
///
/// ```dart
/// await ctx.run(
///   FirebaseCreateTesterGroup(
///     project: '1234567890',
///     alias: 'qa-team',
///     displayName: 'QA team',
///     emails: ['a@b.c'],
///   ),
/// );
/// await ctx.run(
///   FirebaseDistribute(build.path, app: app, groups: ['qa-team']),
/// );
/// ```
///
/// Groups are per project, not per app. [project] is the project number: the
/// second part of the app ID, `1:1234567890:android:abc`.
///
/// A group that already exists is not an error: the result has `created`
/// false, its name and display name are left as they are, and any [emails] are
/// still added to it. Testers who are not yet testers of the project are
/// created.
///
/// The alias and the emails are checked before signing in. Any other refusal
/// from Firebase is an `ActionFailed`.
class FirebaseCreateTesterGroup
    extends LaneAction<FirebaseCreateTesterGroupResult> {
  /// Creates the action.
  const FirebaseCreateTesterGroup({
    required this.project,
    required this.alias,
    this.displayName,
    this.emails = const [],
    this.emailsFile,
    this.serviceAccountFile,
    this.client,
  });

  /// The Firebase project number, such as `1234567890`.
  final String project;

  /// The group alias: the id that releases are distributed to.
  final String alias;

  /// The name shown in the Firebase console. Defaults to [alias].
  final String? displayName;

  /// Email addresses of testers to add to the group.
  final List<String> emails;

  /// A file of tester emails, added to [emails]. One per line or separated by
  /// commas; blank lines and lines starting with `#` are ignored.
  final String? emailsFile;

  /// The service account JSON file to sign in with.
  ///
  /// Defaults to the `GOOGLE_APPLICATION_CREDENTIALS` environment variable, and
  /// then to Application Default Credentials. See [connectToFirebase].
  final String? serviceAccountFile;

  /// An already authorized HTTP client to use instead of signing in.
  ///
  /// Mostly for tests. It is not closed by the action.
  final http.Client? client;

  @override
  String describe() =>
      'Create tester group $alias in Firebase project $project';

  /// In a dry run: a result for a group that was created. Nothing is sent.
  ///
  /// The project number, alias and emails are still checked.
  @override
  FirebaseCreateTesterGroupResult dryRunResult(LaneContext ctx) {
    final name = _groupName();
    return FirebaseCreateTesterGroupResult(
      alias: alias,
      name: name,
      created: true,
      testersAdded: _emails(readFileIfPresent: true),
    );
  }

  @override
  Future<FirebaseCreateTesterGroupResult> run(LaneContext ctx) async {
    final name = _groupName();
    final testers = _emails();
    final display = (displayName ?? '').trim();
    return withFirebaseClient(ctx, client, serviceAccountFile, (web) async {
      var created = true;
      try {
        await sendFirebaseJson(
          web,
          'POST',
          '$firebaseHost/v1/projects/$project/groups'
              '?groupId=${Uri.encodeQueryComponent(alias)}',
          {'displayName': display.isEmpty ? alias : display},
          'create the tester group $alias',
        );
        ctx.logger.info('  created group $alias');
      } on FirebaseRequestFailed catch (error) {
        if (error.statusCode != 409) rethrow;
        created = false;
        ctx.logger.info('  group $alias already exists');
      }
      for (final batch in firebaseEmailBatches(testers, _joinBatchSize)) {
        await sendFirebaseJson(
          web,
          'POST',
          '$firebaseHost/v1/$name:batchJoin',
          {'emails': batch, 'createMissingTesters': true},
          'add testers to the group $alias',
        );
      }
      if (testers.isNotEmpty) {
        ctx.logger.info('  added ${testers.length} tester(s) to $alias');
      }
      return FirebaseCreateTesterGroupResult(
        alias: alias,
        name: name,
        created: created,
        testersAdded: testers,
      );
    });
  }

  String _groupName() {
    firebaseProjectName(project);
    return 'projects/$project/groups/${_checkAlias(alias)}';
  }

  List<String> _emails({bool readFileIfPresent = false}) {
    if (emails.isEmpty && emailsFile == null) return const [];
    return collectEmails(
      emails,
      emailsFile,
      readFileIfPresent: readFileIfPresent,
    );
  }
}

/// What [FirebaseDeleteTesterGroup] did.
class FirebaseDeleteTesterGroupResult {
  /// Creates a result.
  const FirebaseDeleteTesterGroupResult({
    required this.alias,
    required this.deleted,
  });

  /// The group alias.
  final String alias;

  /// Whether the group was deleted now. False if there was no such group.
  final bool deleted;
}

/// Deletes a tester group from a Firebase project.
///
/// ```dart
/// await ctx.run(
///   FirebaseDeleteTesterGroup(project: '1234567890', alias: 'qa-team'),
/// );
/// ```
///
/// The testers stay in the project; only the group goes. A group that does not
/// exist is not an error: the result has `deleted` false. Any other refusal
/// from Firebase is an `ActionFailed`.
class FirebaseDeleteTesterGroup
    extends LaneAction<FirebaseDeleteTesterGroupResult> {
  /// Creates the action.
  const FirebaseDeleteTesterGroup({
    required this.project,
    required this.alias,
    this.serviceAccountFile,
    this.client,
  });

  /// The Firebase project number, such as `1234567890`.
  final String project;

  /// The alias of the group to delete.
  final String alias;

  /// The service account JSON file to sign in with.
  ///
  /// Defaults to the `GOOGLE_APPLICATION_CREDENTIALS` environment variable, and
  /// then to Application Default Credentials. See [connectToFirebase].
  final String? serviceAccountFile;

  /// An already authorized HTTP client to use instead of signing in.
  ///
  /// Mostly for tests. It is not closed by the action.
  final http.Client? client;

  @override
  String describe() =>
      'Delete tester group $alias from Firebase project $project';

  /// In a dry run: a result for a group that was deleted. Nothing is sent.
  ///
  /// The project number and alias are still checked.
  @override
  FirebaseDeleteTesterGroupResult dryRunResult(LaneContext ctx) {
    _groupName();
    return FirebaseDeleteTesterGroupResult(alias: alias, deleted: true);
  }

  @override
  Future<FirebaseDeleteTesterGroupResult> run(LaneContext ctx) async {
    final name = _groupName();
    return withFirebaseClient(ctx, client, serviceAccountFile, (web) async {
      try {
        await sendFirebaseJson(
          web,
          'DELETE',
          '$firebaseHost/v1/$name',
          const {},
          'delete the tester group $alias',
        );
      } on FirebaseRequestFailed catch (error) {
        if (error.statusCode != 404) rethrow;
        ctx.logger.info('  group $alias does not exist');
        return FirebaseDeleteTesterGroupResult(alias: alias, deleted: false);
      }
      ctx.logger.info('  deleted group $alias');
      return FirebaseDeleteTesterGroupResult(alias: alias, deleted: true);
    });
  }

  String _groupName() {
    firebaseProjectName(project);
    return 'projects/$project/groups/${_checkAlias(alias)}';
  }
}
