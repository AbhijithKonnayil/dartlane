# dartlane_google_play

Google Play actions and ready-made lanes for Dartlane.

Part of [Dartlane](https://github.com/AbhijithKonnayil/dartlane): release automation for Flutter, written in Dart. It builds Android APKs and app bundles and ships them to Firebase App Distribution and Google Play. It is an early preview, so APIs may still change before `0.1.0`.

This package uploads an Android App Bundle to a Google Play track and reads the releases on a track. It has been tested against a fake Play API, not yet against a live Play Console account.

## Install

In your app, after `dartlane init`:

```sh
cd dartlane
dart pub add dartlane_google_play
```

`dartlane init` does not add it yet. In `dartlane/lanes.dart`, import it and add its lanes:

```dart
import 'package:dartlane_google_play/dartlane_google_play.dart';

// in the lanes map:
...playLanes(),
```

## Sign in

Use one of these. The account needs access to your app in Play Console.

- A service account key (best for CI). Set `GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json`, or give the file directly (below). Never commit the key.
- Your own login on a laptop. Ask for Play access when you sign in (not yet tested against Google Play):

  ```sh
  gcloud auth application-default login \
    --scopes=https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/androidpublisher
  ```

- On Google Cloud, the attached service account, with nothing to set.

`GOOGLE_APPLICATION_CREDENTIALS` must be set in your shell or CI environment, not in `.env`, and must point to a service account key. Workload Identity Federation files are not supported there.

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

## Upload a build

```dart
final build = await ctx.run(FlutterBuild.appBundle(flavor: 'prod'));
await ctx.run(
  PlayUpload(
    build.path,
    packageName: 'com.example.app',
    track: PlayTrack.internal,
    releaseNotes: {'en-US': 'Fixes login'},
  ),
);
```

Actions: `PlayUpload` and `PlayTrackVersions`. Ready-made lanes: `playLanes()` (`play_upload` and `play_version`). Doctor check: `playChecks()`.

Or run the ready-made lane:

```sh
dartlane run play_upload --package=com.example.app --file=app.aab --track=internal
```

## Before the first upload

- The app must already exist in Play Console and have had one manual upload. Until it leaves draft state, only `--status=draft` is accepted.
- Create a service account key in Google Cloud, then invite its email under Play Console > Users and permissions with release access to the app. IAM roles alone are not enough.
- Every upload needs a `versionCode` higher than any earlier upload.

See [Google Play](https://dartlane.aioncw.com/docs/google-play/) for usage, and the [design note](https://github.com/AbhijithKonnayil/dartlane/blob/dev/docs/google-play-lane.md).

## License

BSD 3-Clause. See [LICENSE](LICENSE).
