// Uploads a signed app bundle to Google Play, on the internal track:
//
//     dartlane run internal --package=com.example.app --file=app.aab --dry-run
//
// To sign in, set GOOGLE_APPLICATION_CREDENTIALS to the key file of a service
// account that has access to the app in Play Console.
//
// Docs: https://dartlane.aioncw.com/docs/google-play/

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_google_play/dartlane_google_play.dart';

Future<void> main(List<String> args) => dartlane(
  args,
  lanes: {
    // The ready-made play_upload and play_version lanes.
    ...playLanes(),

    'internal': Lane('Upload to the internal track', (ctx) async {
      ctx.args.expectOnly(['package', 'file']);
      final result = await ctx.run(
        PlayUpload(
          ctx.args.requireString('file'),
          packageName: ctx.args.requireString('package'),
          releaseNotes: {'en-US': 'Fixes login'},
        ),
      );
      ctx.logger.success('Uploaded versionCode ${result.versionCode}');
    }),
  },
  checks: playChecks(),
);
