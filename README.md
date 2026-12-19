<p align="center">
  <img src="assets/dartlane.png" alt="Dartlane logo" width="160">
</p>

<h1 align="center">Dartlane</h1>

<p align="center">
  Release automation for Flutter and Dart, written in Dart.<br>
  A Dart-native alternative to fastlane: no Ruby, typed lanes, one command locally and on CI.
</p>

> **Status: early preview.** All five packages are on
> [pub.dev](https://pub.dev/packages/dartlane). Today Dartlane builds **Android**
> APKs and app bundles and ships them to **Firebase App Distribution** and
> **Google Play**. iOS builds and App Store publishing are not supported yet.
> APIs and names may still change before `0.1.0`. Docs: <https://dartlane.aioncw.com>.

## Why Dartlane

Flutter teams that automate releases usually reach for fastlane or a pile of shell
scripts. Dartlane aims to fix the pain points of that setup:

- **No Ruby toolchain.** No Ruby, Bundler or gem conflicts on fresh machines and CI.
- **Lanes in Dart.** Typed, testable and refactorable, in the language you already write.
- **Flutter-aware.** Versioning, flavors and build commands are first-class, not glue.
- **Fast to start.** The goal is a working lane in under 2 minutes from `dartlane init`.

## Concepts

- **Action:** one reusable, typed step (for example `FlutterBuild`, `FirebaseDistribute`).
  It takes typed params and returns a typed result.
- **Lane:** a workflow you write as a Dart function that calls actions in order and
  passes results between them.

New here? Follow the [quick start](docs/quick-start.md), then read how to [write a lane and an action](docs/writing-lanes-and-actions.md).

## Quick look

```sh
dart pub global activate dartlane   # installs the latest version, prereleases included
dartlane init          # create a nested dartlane/ package in your Flutter app
dartlane list          # show available lanes
dartlane doctor        # check your environment
dartlane run build     # run a lane
dartlane run build --dry-run   # preview what it would do (best effort)
```

`dartlane run <lane> [arguments]` starts `dartlane/lanes.dart`, passes the
arguments through and exits with the lane's exit code. `dart run dartlane/lanes.dart <lane>`
does the same without the CLI, which is what you want on CI.

A lane is a Dart function in `dartlane/lanes.dart`:

```dart
Future<void> main(List<String> args) => dartlane(args, lanes: {
  'beta': Lane('Build and ship to QA', (ctx) async {
    await ctx.run(const FlutterAnalyze());
    final build = await ctx.run(FlutterBuild.apk(flavor: Config.flavor));
    await ctx.run(
      FirebaseDistribute(build.path, app: Config.firebaseAppId, groups: ['qa']),
    );
  }),
});
```

## Ready-made lanes

Action packages ship lanes, so common steps run without writing one:

```sh
dartlane run flutter_build_apk --flavor=prod --mode=release
dartlane run firebase_distribute --app=<id> --file=app.apk --groups=qa
dartlane run play_upload --package=com.example.app --file=app.aab --track=internal
```

`dartlane init` registers the Flutter and Firebase lanes: `flutter_build_apk`, `flutter_build_appbundle`, `flutter_pub_get`, `flutter_analyze`, `flutter_test` and `firebase_distribute`. The Google Play lanes, `play_upload` and `play_version`, need [`dartlane_google_play`](packages/dartlane_google_play/README.md) added by hand. Run `dartlane list` to see what you have.

## Roadmap

| Release | Scope |
|---|---|
| **0.1.0** (preview published) | CLI (`init`, `run`, `list`, `doctor`, `update`), Flutter build/analyze/test/version actions, Firebase App Distribution, Google Play upload, `--dry-run`, correct exit codes. Android only. |
| **0.2** | Git tag and changelog, Slack/Discord notify, compile cache, action scaffolder, lane hooks. |
| **Later** | iOS via the App Store Connect API, fastlane migration helper. |

iOS signing and App Store Connect are not part of 0.1.0.

## Packages

A pub workspace (Dart 3.10+) with five packages:

| Package | Purpose |
|---|---|
| [`dartlane`](https://pub.dev/packages/dartlane) | The CLI |
| [`dartlane_core`](https://pub.dev/packages/dartlane_core) | `LaneAction`, `LaneContext`, runner, shell/HTTP/secrets interfaces, errors, test fakes |
| [`dartlane_flutter`](https://pub.dev/packages/dartlane_flutter) | Build, pub get, analyze, test and version actions |
| [`dartlane_firebase`](https://pub.dev/packages/dartlane_firebase) | Firebase App Distribution actions |
| [`dartlane_google_play`](https://pub.dev/packages/dartlane_google_play) | Google Play upload and track actions |

Want to add your own? See [writing lanes and actions](docs/writing-lanes-and-actions.md).

## Repository layout

```text
packages/  the dartlane CLI, core and the action packages
example/   a Flutter app used to try Dartlane end to end
assets/    logo and images
docs/      guides, PRD and the GitHub issue plan
website/   the landing page and docs site (Astro Starlight)
tool/      maintenance scripts
```

## Try it from source

For contributors. To use Dartlane, install it from pub.dev as above. The example app's `dartlane/` folder is generated and git-ignored. Recreate it
from the current code whenever the CLI or the templates change:

```sh
dart pub get                       # once, from the repo root
dart run melos run example:reset   # delete example/flutter_app/dartlane and run dartlane init again
cd example/flutter_app
dart run ../../packages/dartlane/bin/dartlane.dart run build
```

`example:reset` deletes everything in that folder, including files you added.

## Project planning

The roadmap is tracked as GitHub milestones and issues, generated from
[`docs/github-plan.md`](docs/github-plan.md) by a script. It needs the
[GitHub CLI](https://cli.github.com) and `gh auth login`.

```sh
DRY_RUN=1 ./tool/create_github_issues.sh   # preview
./tool/create_github_issues.sh             # create labels, milestones and issues
```

Re-running is safe: issues whose title already exists are skipped.

## Contributing

The project is at an early stage. Releasing is described in [docs/releasing.md](docs/releasing.md). Check the open issues, especially those labelled
`good first issue`, and open an issue before starting larger changes.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
