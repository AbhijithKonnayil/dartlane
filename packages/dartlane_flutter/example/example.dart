// Flutter lanes. In a project set up with `dartlane init`, this is
// `dartlane/lanes.dart`:
//
//     dartlane run release --dry-run
//     dartlane run flutter_build_apk --flavor=prod
//
// Docs: https://dartlane.aioncw.com/docs/flutter/

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_flutter/dartlane_flutter.dart';

Future<void> main(List<String> args) => dartlane(
  args,
  lanes: {
    // Ready-made lanes such as flutter_build_apk and flutter_test.
    ...flutterLanes(),

    'release': Lane('Test, bump the build number and build', (ctx) async {
      await ctx.run(const FlutterPubGet());
      await ctx.run(const FlutterAnalyze());
      await ctx.run(const FlutterTest());

      final version = await ctx.run(
        const BumpPubspecVersion(VersionBump.build),
      );
      final build = await ctx.run(
        FlutterBuild.appBundle(
          buildName: version.name,
          buildNumber: version.buildNumber,
        ),
      );
      ctx.logger.success(
        '${ctx.dryRun ? 'Would build' : 'Built'} ${build.path}',
      );
    }),
  },
  checks: flutterChecks(),
);
