// Sends a built APK to testers with Firebase App Distribution. In a project set
// up with `dartlane init`, this is `dartlane/lanes.dart`:
//
//     dartlane run beta --app=<firebase app id> --file=<app.apk> --dry-run
//
// To sign in, set GOOGLE_APPLICATION_CREDENTIALS to a service account key file.
//
// Docs: https://dartlane.aioncw.com/docs/firebase/

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_firebase/dartlane_firebase.dart';

Future<void> main(List<String> args) => dartlane(
  args,
  lanes: {
    // The ready-made firebase_distribute lane.
    ...firebaseLanes(),

    'beta': Lane('Ship a build to the qa group', (ctx) async {
      ctx.args.expectOnly(['app', 'file']);
      final release = await ctx.run(
        FirebaseDistribute(
          ctx.args.requireString('file'),
          app: ctx.args.requireString('app'),
          groups: ['qa'],
          releaseNotes: 'Fixes login',
        ),
      );
      ctx.logger.success(
        ctx.dryRun ? 'Would ship' : 'Release: ${release.testingUri}',
      );
    }),
  },
  checks: firebaseChecks(),
);
