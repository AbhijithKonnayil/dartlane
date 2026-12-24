// A custom action and a lane that uses it. Run it with:
//
//     dart run example/example.dart sha
//     dart run example/example.dart sha --dry-run
//
// Docs: https://dartlane.aioncw.com/docs/writing-lanes-and-actions/

import 'package:dartlane_core/dartlane_core.dart';

/// Reads the short hash of the current git commit.
class GitSha extends LaneAction<String> {
  /// Creates the action.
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
