# dartlane_core

The runtime behind Dartlane: lanes, actions, the lane context, the runner and test fakes. Use it to write your own actions or action packages.

Part of [Dartlane](https://github.com/AbhijithKonnayil/dartlane): release automation for Flutter, written in Dart. It builds Android APKs and app bundles and ships them to Firebase App Distribution and Google Play. It is an early preview, so APIs may still change before `0.1.0`.

## Install

In your app, after `dartlane init`:

```sh
cd dartlane
dart pub add dartlane_core
```

`dartlane init` already adds it.

## Write an action and a lane

An action is one typed, reusable step. A lane is a function that runs actions.

```dart
import 'package:dartlane_core/dartlane_core.dart';

class GitSha extends LaneAction<String> {
  const GitSha();

  @override
  String describe() => 'Read the git commit';

  @override
  Future<String> run(LaneContext ctx) async {
    final result = await ctx.sh(
      'git',
      ['rev-parse', '--short', 'HEAD'],
      streamOutput: false,
    );
    return result.stdout.trim();
  }

  // What the next step gets in a dry run, where run() is not called.
  @override
  String dryRunResult(LaneContext ctx) => 'abc1234';
}

Future<void> main(List<String> args) => dartlane(
  args,
  lanes: {
    'sha': Lane('Print the commit', (ctx) async {
      final sha = await ctx.run(const GitSha());
      ctx.logger.success(sha);
    }),
  },
);
```

Inside an action, use `ctx.sh` for commands, `ctx.http` for requests, `ctx.secrets` for credentials and `ctx.logger` for output, so tests can replace them. Throw `UserError` for a mistake the user can fix and `ActionFailed` when a step fails.

## Test it

`FakeLaneContext` runs no commands and makes no network calls:

```dart
import 'package:dartlane_core/testing.dart';

final ctx = FakeLaneContext();
ctx.shell.stub('git rev-parse --short HEAD', stdout: 'f00ba47\n');

expect(await ctx.run(const GitSha()), 'f00ba47');
expect(ctx.shell.commands, ['git rev-parse --short HEAD']);
```

See [Writing lanes and actions](https://dartlane.aioncw.com/docs/writing-lanes-and-actions/) for the full guide.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
