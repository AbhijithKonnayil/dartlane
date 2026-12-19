# dartlane_firebase

Firebase App Distribution actions and a ready-made lane for Dartlane.

Part of [Dartlane](https://github.com/AbhijithKonnayil/dartlane): release automation for Flutter, written in Dart. It builds Android APKs and app bundles and ships them to Firebase App Distribution and Google Play. It is an early preview, so APIs may still change before `0.1.0`.

## Install

In your app, after `dartlane init`:

```sh
cd dartlane
dart pub add dartlane_firebase
```

`dartlane init` already adds it.

## Sign in

Use one of these:

- A service account with the *Firebase App Distribution Admin* role. Set `GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json`, or give the file directly (below). Never commit the key.
- Your own login on a laptop: `gcloud auth application-default login`.
- On Google Cloud, the attached service account, with nothing to set.

`GOOGLE_APPLICATION_CREDENTIALS` must be set in your shell or CI environment, not in `.env`, and must point to a service account key. Workload Identity Federation files are not supported there.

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

## Ship a build

```dart
final build = await ctx.run(FlutterBuild.apk());
await ctx.run(
  FirebaseDistribute(
    build.path,
    app: '1:1234567890:android:abc123',
    groups: ['qa'],
    releaseNotes: 'Fixes login',
  ),
);
```

Or use the ready-made lane. Add `...firebaseLanes()` to your `lanes` map (`init` does this), then:

```sh
dartlane run firebase_distribute --app=<app id> --file=<app.apk> --groups=qa
```

Without groups or testers the file is uploaded but nobody is notified.

## Actions

| Action | What it does |
|---|---|
| `FirebaseDistribute` | Uploads a build and notifies testers. |
| `FirebaseGetLatestRelease` | Reads the newest release. |
| `FirebaseDeleteReleases` | Deletes releases, for example all but the newest 20. This cannot be undone. |
| `FirebaseAddTesters`, `FirebaseRemoveTesters` | Manage testers. |
| `FirebaseCreateTesterGroup`, `FirebaseDeleteTesterGroup` | Manage tester groups. |

Pass `checks: firebaseChecks()` to `dartlane(...)` so `dartlane doctor` checks your credentials.

See [Firebase App Distribution](https://dartlane.aioncw.com/docs/firebase/) for details.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
