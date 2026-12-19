# dartlane_flutter

Flutter actions and ready-made lanes for Dartlane: build, analyze, test and version.

Part of [Dartlane](https://github.com/AbhijithKonnayil/dartlane): release automation for Flutter, written in Dart. It builds Android APKs and app bundles and ships them to Firebase App Distribution and Google Play. It is an early preview, so APIs may still change before `0.1.0`.

## Install

In your app, after `dartlane init`:

```sh
cd dartlane
dart pub add dartlane_flutter
```

`dartlane init` already adds it.

## Use it in a lane

```dart
await ctx.run(const FlutterPubGet());
await ctx.run(const FlutterAnalyze());
await ctx.run(const FlutterTest());

final version = await ctx.run(const BumpPubspecVersion(VersionBump.build));
final build = await ctx.run(
  FlutterBuild.appBundle(
    flavor: 'prod',
    buildName: version.name,
    buildNumber: version.buildNumber,
  ),
);
ctx.logger.success('Built ${build.path}');
```

| Action | What it does |
|---|---|
| `FlutterBuild` (`.apk`, `.appBundle`) | Builds, and returns the path of the built file. |
| `FlutterPubGet` | Runs `flutter pub get`. |
| `FlutterAnalyze` | Fails the lane on analyzer findings. |
| `FlutterTest` | Runs tests, optionally with coverage. |
| `ReadPubspecVersion` | Reads `version:` from `pubspec.yaml`. |
| `BumpPubspecVersion` | Bumps the major, minor, patch or build number. |

## Ready-made lanes

Add `...flutterLanes()` to your `lanes` map (`init` does this), then:

```sh
dartlane run flutter_build_apk --flavor=prod --dart-define=ENV=prod
dartlane run flutter_build_appbundle --build-name=1.2.0 --build-number=12
dartlane run flutter_test --coverage
```

The other two are `flutter_pub_get` and `flutter_analyze`. The build lanes also accept `--target`, `--mode`, `--obfuscate` and `--split-debug-info`.

Pass `checks: flutterChecks()` to `dartlane(...)` so `dartlane doctor` checks your Flutter setup.

See [Flutter actions and lanes](https://dartlane.aioncw.com/docs/flutter/) for details.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
