import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_firebase/src/firebase_credentials.dart';

const _docs =
    'https://cloud.google.com/docs/authentication/provide-credentials-adc';

/// Reports whether Google credentials can be found, for `dartlane doctor`.
///
/// It only looks for a credentials file and never signs in. On Google Cloud
/// the credentials come from the machine and need no file, so a failure is a
/// warning, not an error.
class FirebaseCredentialsCheck extends DoctorCheck {
  /// Creates the check. [serviceAccountFile] is the path the lane passes to
  /// `FirebaseDistribute`, if it passes one.
  const FirebaseCredentialsCheck({this.serviceAccountFile});

  /// The service account file the lane uses, if set explicitly.
  final String? serviceAccountFile;

  @override
  String get name => 'Firebase credentials';

  @override
  bool get isRequired => false;

  @override
  Future<DoctorResult> run(LaneContext ctx) async {
    final path = serviceAccountFileFor(ctx, explicit: serviceAccountFile);
    if (path != null) {
      return File(path).existsSync()
          ? DoctorResult.pass('service account file $path')
          : DoctorResult.fail(
              'Service account file not found: $path',
              fix: 'Check the path, or download a new JSON key.',
            );
    }
    final adc = wellKnownCredentialsFile(ctx.env);
    if (adc != null && File(adc).existsSync()) {
      return DoctorResult.pass('Application Default Credentials ($adc)');
    }
    return const DoctorResult.fail(
      'No Google credentials found.',
      fix:
          'Set GOOGLE_APPLICATION_CREDENTIALS to a service account JSON file, '
          'or run `gcloud auth application-default login`. Ignore this on '
          'Google Cloud, where the machine provides credentials. See $_docs',
    );
  }
}

/// The checks `dartlane doctor` runs for Firebase.
///
/// ```dart
/// dartlane(args, lanes: {...}, checks: [
///   ...flutterChecks(),
///   ...firebaseChecks(),
/// ]);
/// ```
List<DoctorCheck> firebaseChecks({String? serviceAccountFile}) => [
  FirebaseCredentialsCheck(serviceAccountFile: serviceAccountFile),
];
