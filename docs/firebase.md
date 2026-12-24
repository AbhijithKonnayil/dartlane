# Firebase App Distribution actions and lanes

Actions, a ready-made lane and a doctor check for sending builds to testers with Firebase App Distribution.

They live in the `dartlane_firebase` package, which `dartlane init` already adds to
your project:

```dart
import 'package:dartlane_firebase/dartlane_firebase.dart';
```

## Sign in

Every action signs in the same way, in this order:

1. The `serviceAccountFile:` option, or `--service-account` on the lane.
2. The `GOOGLE_APPLICATION_CREDENTIALS` environment variable (a service account
   JSON key).
3. Application Default Credentials: `gcloud auth application-default login` on a
   laptop, or the attached service account on Google Cloud.

You can also give the key file directly, which takes priority over the variable. In your own lane, pass `serviceAccountFile` to the action:

```dart
await ctx.run(
  FirebaseDistribute(
    build.path,
    app: '1:1234567890:android:abc123',
    serviceAccountFile: '/path/to/key.json',
  ),
);
```

With the ready-made lane, pass `--service-account`:

```sh
dartlane run firebase_distribute --app=<app id> --file=<app.apk> \
  --service-account=/path/to/key.json
```

The file given by the option or the variable must be a service account key.
Other credential files, such as Workload Identity Federation ones, are rejected.
The variable is not read from `.env`.

For CI, use a service account with the *Firebase App Distribution Admin* role.
The private key is masked in the log, and a missing or unusable key fails the
lane before anything is sent. `dartlane doctor` reports whether credentials can
be found; add the check in `lanes.dart`:

```dart
dartlane(args, lanes: {...}, checks: [...flutterChecks(), ...firebaseChecks()]);
```

## The ready-made lane

Spread `firebaseLanes()` into the `lanes` map:

```dart
lanes: {...firebaseLanes(), 'beta': Lane(...)},
```

`firebase_distribute` runs `FirebaseDistribute`:

```sh
dartlane run firebase_distribute --app=1:123:android:abc --file=app.apk \
  --groups=qa --release-notes="Fixes login"
```

`--app` and `--file` are required. Optional: `--groups` and `--testers` (comma
separated or repeated), `--release-notes`, `--release-notes-file`,
`--testers-file`, `--groups-file` and `--service-account`. An unknown option is
an error. The other actions below have no lane yet; call them from your own lane.

## Where to find the IDs

- **App ID** (`app`), such as `1:1234567890:android:abc123`: Firebase console,
  Project settings.
- **Project number** (`project`), such as `1234567890`: the second part of the
  app ID. Testers and groups belong to the project, not to one app.

## Actions

Call an action with `ctx.run`; it returns the result and logs the step.

### FirebaseDistribute

Uploads an APK, app bundle or IPA, sets the release notes and notifies testers
and groups.

```dart
final build = await ctx.run(FlutterBuild.apk());
final release = await ctx.run(
  FirebaseDistribute(
    build.path,
    app: '1:1234567890:android:abc123',
    groups: ['qa'],
    testers: ['a@b.c'],
    releaseNotes: 'Fixes login',
  ),
);
print(release.testingUri);
```

Release notes, testers and groups can also come from files with
`releaseNotesFile`, `testersFile` and `groupsFile` (one item per line or
separated by commas; blank lines and lines starting with `#` are ignored).
Giving both `releaseNotes` and `releaseNotesFile` is an error.

The file is always the one you pass, usually `BuildResult.path`; it is never
searched for. The result, `DistributionResult`, has `releaseName`, `outcome`
(`created`, `updated` or `unmodified`), `distributed`, `displayVersion`,
`buildVersion`, `consoleUri` and `testingUri`. With no testers and no groups the
file is still uploaded, a warning says nobody was notified, and `distributed` is
false. Every failure, such as a missing file or a rejected upload, throws and
fails the lane.

### FirebaseGetLatestRelease

Finds the newest release of an app, or null if there is none yet, which is not
an error. Handy for choosing the next build number:

```dart
final latest = await ctx.run(
  const FirebaseGetLatestRelease(app: '1:1234567890:android:abc123'),
);
final next = (int.tryParse(latest?.buildVersion ?? '') ?? 0) + 1;
```

A `FirebaseRelease` has `name`, `displayVersion`, `buildVersion`, `createTime`,
`consoleUri`, `testingUri` and `releaseNotes`.

### FirebaseDeleteReleases

Deletes old releases. You must say what to delete, and it never deletes every
release. Give exactly one of:

```dart
// Keep the 20 newest, delete the rest.
await ctx.run(const FirebaseDeleteReleases(app: app, keepNewest: 20));

// Delete these. A release ID or a full release name both work.
await ctx.run(const FirebaseDeleteReleases(app: app, releases: ['0abc123']));
```

`keepNewest` must be at least 1. Deleting cannot be undone, so look first with
`plan`, which only reads:

```dart
const cleanup = FirebaseDeleteReleases(app: app, keepNewest: 20);
final doomed = await cleanup.plan(ctx);
ctx.logger.info('Would delete:\n${doomed.join('\n')}');
if (!ctx.dryRun) await ctx.run(cleanup);
```

In a dry run, named releases are listed. With `keepNewest` a dry run only
describes the rule, because it cannot know which releases that is without asking
Firebase; call `plan` for the real list. The result has `deleted`, the full names
of the deleted releases.

### FirebaseAddTesters and FirebaseRemoveTesters

Add testers to a project, or remove them. Emails come from `emails`, a file
(`emailsFile`), or both.

```dart
await ctx.run(
  const FirebaseAddTesters(project: '1234567890', emails: ['a@b.c']),
);
await ctx.run(
  const FirebaseRemoveTesters(project: '1234567890', emailsFile: 'old.txt'),
);
```

Both return the emails Firebase changed. A tester who is already added is not an
error. Every address is checked before signing in, and giving no email at all is
an error.

### FirebaseCreateTesterGroup and FirebaseDeleteTesterGroup

Create a group before distributing to it, instead of failing on an unknown alias.

```dart
await ctx.run(
  const FirebaseCreateTesterGroup(
    project: '1234567890',
    alias: 'qa-team',           // lower case letters, digits, hyphens
    displayName: 'QA team',     // optional, defaults to the alias
    emails: ['a@b.c'],          // optional, or emailsFile
  ),
);
await ctx.run(
  const FirebaseDeleteTesterGroup(project: '1234567890', alias: 'qa-team'),
);
```

A group that already exists is an outcome, not an error: `created` is false, and
any emails are still added to it. Deleting a group that does not exist gives
`deleted: false`. Deleting a group keeps its testers in the project.

## Dry runs

`dartlane run <lane> --dry-run` describes each step and sends nothing. The app ID,
project number, aliases and emails are still checked, so a dry run catches
mistakes. Files that an earlier step has not written yet are not required.

## Source layout

The package follows the layout recommended in
[Writing lanes and actions](writing-lanes-and-actions.md):

```text
lib/
  dartlane_firebase.dart      # export lines only
  src/
    models/                   # FirebaseRelease, DistributionResult and the
                              # other result types
    actions/                  # the actions above
    checks/                   # firebaseChecks()
    firebase_lanes.dart       # firebaseLanes()
```
