# dartlane

The Dartlane command line. Write release workflows ("lanes") in Dart and run them with one command, locally and on CI.

Part of [Dartlane](https://github.com/AbhijithKonnayil/dartlane): release automation for Flutter, written in Dart. It builds Android APKs and app bundles and ships them to Firebase App Distribution and Google Play. It is an early preview, so APIs may still change before `0.1.0`.

## Install

Needs Dart 3.10 or newer, and Flutter on your `PATH`.

```sh
dart pub global activate dartlane
```

## Get started

From your Flutter app's root:

```sh
dartlane init                  # create a dartlane/ package with a first lane
dartlane doctor                # check your setup
dartlane list                  # show the lanes
dartlane run build --dry-run   # preview a lane (best effort)
dartlane run build             # build a release APK
```

`init` creates a separate `dartlane/` package with its own dependencies, so your app's `pubspec.yaml` isn't changed. To remove Dartlane from a project, delete that folder.

A lane is a Dart function in `dartlane/lanes.dart` that runs actions in order:

```dart
'beta': Lane('Build and ship to QA', (ctx) async {
  await ctx.run(const FlutterAnalyze());
  final build = await ctx.run(FlutterBuild.apk());
  await ctx.run(
    FirebaseDistribute(build.path, app: '<firebase app id>', groups: ['qa']),
  );
}),
```

## Commands

| Command | What it does |
|---|---|
| `dartlane init` | Creates the `dartlane/` package. `--force` overwrites its generated files. |
| `dartlane run <lane> [arguments]` | Runs a lane and exits with its exit code. `--dry-run` previews it. |
| `dartlane list` | Lists the lanes. |
| `dartlane doctor` | Checks Dart, the project and what your lanes need. |
| `dartlane update` | Installs the latest version from pub.dev. |

Add `--verbose` to see the commands that are run. On CI you can skip the global install and use `dart run dartlane/lanes.dart <lane>` after `dart pub get` in `dartlane/`.

## Documentation

- [Quick start](https://dartlane.aioncw.com/docs/quick-start/)
- [Writing lanes and actions](https://dartlane.aioncw.com/docs/writing-lanes-and-actions/)
- [Running lanes on CI](https://dartlane.aioncw.com/docs/ci/)

## License

BSD 3-Clause. See [LICENSE](LICENSE).
