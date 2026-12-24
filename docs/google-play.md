# Google Play actions and lanes

Actions, ready-made lanes and a doctor check for uploading an app bundle to Google Play and reading what is already there.

They live in the `dartlane_google_play` package. Add it to `dartlane/pubspec.yaml`
(`dartlane init` does not add it yet), then import it:

```dart
import 'package:dartlane_google_play/dartlane_google_play.dart';
```

:::caution
This package is an early preview. It has been tested against a fake Google Play
API, not yet against a live Play Console account.
:::

## Before the first upload

Google Play needs a few things in place that Dartlane cannot create for you:

- **The app exists in Play Console and has had one manual upload.** The API
  cannot create an app.
- **A service account with access to the app.** Create it in Google Cloud, enable
  the *Google Play Android Developer API*, then invite the account under Play
  Console, *Users and permissions*, with release access to the app. A 403 from
  Google Play almost always means this step is missing.
- **A signed `.aab`.** Google Play takes app bundles, not APKs. Build one with
  `FlutterBuild.appBundle()`, signed with your registered upload key. Dartlane
  does not manage keystores.
- **A higher `versionCode` than anything already uploaded, on any track.** Google
  Play rejects a reused one.
- **A draft app only accepts `status: draft`.** Finish the app's setup in Play
  Console before releasing for real.

## Sign in

Every action signs in the same way, in this order:

1. The `serviceAccountFile:` option, or `--service-account` on the lane.
2. The `GOOGLE_APPLICATION_CREDENTIALS` environment variable (a service account
   JSON key).
3. Application Default Credentials: your own login on a laptop, or the attached
   service account on Google Cloud. Either account needs access to the app in
   Play Console.

You can also give the key file directly, which takes priority over the variable. In your own lane, pass `serviceAccountFile` to the action:

```dart
await ctx.run(
  PlayUpload(
    build.path,
    packageName: 'com.example.app',
    serviceAccountFile: '/path/to/key.json',
  ),
);
```

With the ready-made lane, pass `--service-account`:

```sh
dartlane run play_upload --package=com.example.app --file=app.aab \
  --service-account=/path/to/key.json
```

The file given by the option or the variable must be a service account key.
Other credential files, such as Workload Identity Federation ones, are rejected.
The variable is not read from `.env`.

To use your own login, ask for Play access when you sign in. A plain
`gcloud auth application-default login` does not include it:

```sh
gcloud auth application-default login \
  --scopes=https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/androidpublisher
```

This route has not been tested against Google Play yet. Use a service account
key if Google refuses the login or the request.

The private key is masked in the log. Missing or unusable credentials fail the
lane before anything is sent. `dartlane doctor` reports whether credentials can
be found; add the check in `lanes.dart`:

```dart
dartlane(args, lanes: {...}, checks: [...flutterChecks(), ...playChecks()]);
```

## Ready-made lanes

Spread `playLanes()` into the `lanes` map:

```dart
lanes: {...flutterLanes(), ...playLanes(), 'release': Lane(...)},
```

`play_upload` runs `PlayUpload`:

```sh
dartlane run play_upload --package=com.example.app \
  --file=build/app/outputs/bundle/release/app-release.aab \
  --track=internal --release-notes="Fixes login"
```

`--package` and `--file` are required. Optional:

| Option | Meaning |
|---|---|
| `--track` | `internal` (default), `alpha`, `beta`, `production`, or the name of a custom track |
| `--status` | `draft`, `inProgress`, `halted` or `completed` (default) |
| `--user-fraction` | Share of users for a staged rollout, between 0 and 1. Needed with `--status=inProgress`. |
| `--release-name` | A name for the release. Google Play uses the version name if unset. |
| `--release-notes`, `--language` | Release notes and their language tag (default `en-US`) |
| `--release-notes-file` | Release notes from a file. Give this or `--release-notes`, not both. |
| `--mapping-file` | The R8/ProGuard `mapping.txt`, so crash reports are readable |
| `--service-account` | The service account JSON file |

`play_version` runs `PlayTrackVersions` and prints the latest version code on one
track:

```sh
dartlane run play_version --package=com.example.app --track=production
```

An unknown option is an error, so a typo does not go unnoticed.

## Actions

Call an action with `ctx.run`; it returns the result and logs the step.

### PlayUpload

Uploads an app bundle, sets the release on a track and commits it.

```dart
final build = await ctx.run(FlutterBuild.appBundle());
final result = await ctx.run(
  PlayUpload(
    build.path,
    packageName: 'com.example.app',
    track: PlayTrack.internal,
    releaseNotes: {'en-US': 'Fixes login'},
  ),
);
print('versionCode ${result.versionCode}');
```

A staged rollout:

```dart
PlayUpload(
  build.path,
  packageName: 'com.example.app',
  track: PlayTrack.production,
  status: PlayReleaseStatus.inProgress,
  userFraction: 0.1,           // 10% of users
)
```

The action opens an edit, uploads the bundle (and the mapping file, if given),
sets the release on the track, validates and commits. If anything fails after the
edit is opened, the edit is deleted, so nothing is half applied. A commit that
conflicts with another edit is tried once more. Release notes are given by
language tag and may be at most 500 characters each.

The result, `PlayUploadResult`, has `versionCode`, `track`, `status`, `editId`
and `sha256`. Every failure throws and fails the lane. Common ones come with a
hint: a 403 points at *Users and permissions*, a 404 at the package name and the
first manual upload, and a reused `versionCode` at the build number.

Bad input, such as a package name that is not like `com.example.app`, a file that
is not an `.aab`, a staged rollout without a fraction, or release notes that are
too long, is a `UserError` before anything is sent.

### PlayTrackVersions

Reads the releases on one track. Nothing is committed. Handy for choosing the
next version code:

```dart
final live = await ctx.run(
  const PlayTrackVersions(
    packageName: 'com.example.app',
    track: PlayTrack.production,
  ),
);
final next = (live.latestVersionCode ?? 0) + 1;
```

`PlayTrackVersionsResult` has `releases`, `latestVersionCode` and
`latestRelease`. Each `PlayRelease` has `versionCodes`, `status`, `name` and
`userFraction`. A track that has never had a release gives an empty result, not
an error.

Two things to know:

- It reads **one track**. Google Play requires every upload to have a higher
  version code than any earlier one on any track, so if you use several tracks,
  run it once per track and take the highest.
- `name` is the release name set at upload, not the version name, and may be
  empty.

## Tracks and statuses

`PlayTrack` has `internal`, `alpha` (closed testing), `beta` (open testing) and
`production`. For a custom track, use `PlayTrack.custom('my testers')`.
`PlayReleaseStatus` is `draft`, `inProgress`, `halted` or `completed`.

## Dry runs

`dartlane run <lane> --dry-run` describes each step and sends nothing. Opening an
edit counts as a change, so `PlayTrackVersions` returns an empty result in a dry
run. The package name and the other options are still checked. In a dry run the
`.aab` does not need to exist yet, because the build that makes it did not run.

## Source layout

The package follows the layout recommended in
[Writing lanes and actions](writing-lanes-and-actions.md):

```text
lib/
  dartlane_google_play.dart   # export lines only
  src/
    models/                   # PlayTrack, PlayReleaseStatus, PlayUploadResult,
                              # PlayRelease, PlayTrackVersionsResult
    actions/                  # PlayUpload, PlayTrackVersions
    checks/                   # playChecks()
    play_lanes.dart           # playLanes()
```
