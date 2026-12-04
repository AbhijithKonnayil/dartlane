# dartlane_google_play

Google Play actions and ready-made lanes for Dartlane.

Part of [Dartlane](https://github.com/AbhijithKonnayil/dartlane): lanes and actions for Flutter release automation, written in Dart. This package uploads an Android App Bundle to a Google Play track through the Play Developer API, and reads the releases on a track.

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
