# Flutter actions and lanes

Actions, ready-made lanes and doctor checks for building, checking and versioning a Flutter app.

They live in the `dartlane_flutter` package, which `dartlane init` already adds to
your project:

```dart
import 'package:dartlane_flutter/dartlane_flutter.dart';
```

## Ready-made lanes

Spread `flutterLanes()` into the `lanes` map in `dartlane/lanes.dart`:

```dart
Future<void> main(List<String> args) => dartlane(
  args,
  lanes: {...flutterLanes(), 'beta': Lane(...)},
  checks: flutterChecks(),
);
```

| Lane | Runs | Options |
|---|---|---|
| `flutter_build_apk` | `FlutterBuild.apk` | build options below |
| `flutter_build_appbundle` | `FlutterBuild.appBundle` | build options below |
| `flutter_pub_get` | `FlutterPubGet` | `--offline` |
| `flutter_analyze` | `FlutterAnalyze` | `--no-fatal-infos`, `--no-fatal-warnings` |
| `flutter_test` | `FlutterTest` | `--coverage`, test paths as arguments |

The build lanes take `--target=<entrypoint file>`, `--mode=debug|profile|release`
(default `release`), `--flavor`, `--dart-define=KEY=VALUE` (repeatable),
`--build-name`, `--build-number`, `--obfuscate` and `--split-debug-info`. An
unknown option is an error, so a typo does not go unnoticed.

```sh
dartlane run flutter_build_apk --flavor=prod --dart-define=ENV=prod
dartlane run flutter_test --coverage test/unit
```

## Actions

Call an action with `ctx.run`; it returns the result and logs the step.

### FlutterBuild

Builds an APK or an app bundle with `flutter build`.

```dart
final build = await ctx.run(
  FlutterBuild.appBundle(
    flavor: 'prod',
    target: 'lib/main_prod.dart',
    dartDefines: ['ENV=prod'],
    buildName: '1.2.3',
    buildNumber: '45',
  ),
);
print(build.path); // where Flutter put the file
```

`FlutterBuild.apk(...)` and `FlutterBuild.appBundle(...)` are shortcuts for
`FlutterBuild(type: ExecutableType.apk | ExecutableType.appbundle, ...)`.

| Option | Passed as |
|---|---|
| `target` | `--target` |
| `mode` | `--debug`, `--profile` or `--release` (default release) |
| `flavor` | `--flavor` |
| `dartDefines` | one `--dart-define` per `KEY=VALUE` entry |
| `buildName`, `buildNumber` | `--build-name`, `--build-number` |
| `obfuscate`, `splitDebugInfo` | `--obfuscate`, `--split-debug-info` (obfuscate needs a directory) |
| `workingDirectory` | where to run, if not the current directory |

The result, `BuildResult`, has `path`, `type`, `mode`, `target`, `flavor` and
`version` (only set when `buildName` was given). The path is read from Flutter's
own `Built <path>` line, never guessed from the `build/` folder, so flavors work.

A failed build throws and fails the lane. A dart define without `=`, or
`obfuscate` without `splitDebugInfo`, is a `UserError`. In a dry run nothing is
built and `path` is where Flutter normally puts the file, so later steps can
still describe themselves.

### FlutterPubGet, FlutterAnalyze, FlutterTest

Gates that fail the lane on a non-zero exit:

```dart
await ctx.run(const FlutterPubGet());
await ctx.run(const FlutterAnalyze());                  // infos and warnings are fatal
await ctx.run(const FlutterAnalyze(fatalInfos: false));
await ctx.run(const FlutterTest(coverage: true, paths: ['test/unit']));
```

### ReadPubspecVersion and BumpPubspecVersion

Read or change the `version:` in `pubspec.yaml`. Both return a `PubspecVersion`
with `major`, `minor`, `patch`, `preRelease`, `build`, plus `name` (`1.2.3`) and
`buildNumber` (`45`), which suit `FlutterBuild.buildName` and `buildNumber`.

```dart
final next = await ctx.run(const BumpPubspecVersion(VersionBump.build));
await ctx.run(
  FlutterBuild.appBundle(buildName: next.name, buildNumber: next.buildNumber),
);
```

`VersionBump` is `major`, `minor`, `patch` or `build`. Only the version text on
that line changes; the rest of the file and any trailing comment stay. In a dry
run the file is not written and the result is the version it would have.

## Doctor checks

`flutterChecks()` adds two checks to `dartlane doctor`:

- **Flutter SDK:** `flutter --version` works.
- **Flavors:** the product flavors found in `android/app/build.gradle(.kts)`.

Pass `projectDirectory:` if the Flutter project is not the current directory.

## Source layout

The package follows the layout recommended in
[Writing lanes and actions](writing-lanes-and-actions.md):

```text
lib/
  dartlane_flutter.dart       # export lines only
  src/
    models/                   # BuildResult, ExecutableType, BuildMode,
                              # PubspecVersion, VersionBump
    actions/                  # FlutterBuild, FlutterPubGet/Analyze/Test,
                              # Read/BumpPubspecVersion
    checks/                   # flutterChecks() and its checks
    flutter_lanes.dart        # flutterLanes()
```
