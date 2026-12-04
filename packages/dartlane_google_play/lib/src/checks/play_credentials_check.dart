import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_google_play/src/play_credentials.dart';

const _docs = 'https://developers.google.com/android-publisher/getting_started';

/// Reports whether Google credentials can be found, for `dartlane doctor`.
///
/// It only looks for a credentials file and never signs in.
class PlayCredentialsCheck extends DoctorCheck {
  /// Creates the check. [serviceAccountFile] is the path the lane passes to
  /// `PlayUpload`, if it passes one.
  const PlayCredentialsCheck({this.serviceAccountFile});

  /// The service account file the lane uses, if set explicitly.
  final String? serviceAccountFile;

  @override
  String get name => 'Google Play credentials';

  @override
  bool get isRequired => false;

  @override
  Future<DoctorResult> run(LaneContext ctx) async {
    final path = playServiceAccountFileFor(ctx, explicit: serviceAccountFile);
    if (path != null) {
      return File(path).existsSync()
          ? DoctorResult.pass('service account file $path')
          : DoctorResult.fail(
              'Service account file not found: $path',
              fix: 'Check the path, or download a new JSON key.',
            );
    }
    final adc = playWellKnownCredentialsFile(ctx.env);
    if (adc != null && File(adc).existsSync()) {
      return DoctorResult.pass('Application Default Credentials ($adc)');
    }
    return const DoctorResult.fail(
      'No Google credentials found.',
      fix:
          'Set GOOGLE_APPLICATION_CREDENTIALS to a service account JSON file '
          'that has access to your app in Play Console. See $_docs',
    );
  }
}

/// The checks `dartlane doctor` runs for Google Play.
List<DoctorCheck> playChecks({String? serviceAccountFile}) => [
  PlayCredentialsCheck(serviceAccountFile: serviceAccountFile),
];
