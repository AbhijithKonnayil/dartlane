import 'dart:convert';
import 'dart:io';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

const _scopes = ['https://www.googleapis.com/auth/androidpublisher'];

const _docs = 'https://developers.google.com/android-publisher/getting_started';

/// The service account file to sign in with, or null to use Application
/// Default Credentials.
///
/// [explicit] wins; otherwise the `GOOGLE_APPLICATION_CREDENTIALS` environment
/// variable is used. The path is not checked here.
String? playServiceAccountFileFor(LaneContext ctx, {String? explicit}) {
  if (explicit != null && explicit.isNotEmpty) return explicit;
  final fromEnv = ctx.env['GOOGLE_APPLICATION_CREDENTIALS'];
  return fromEnv == null || fromEnv.isEmpty ? null : fromEnv;
}

String? _wellKnownCredentialsFile(Map<String, String> env) {
  if (Platform.isWindows) {
    final appData = env['APPDATA'];
    return appData == null
        ? null
        : p.join(appData, 'gcloud', 'application_default_credentials.json');
  }
  final home = env['HOME'];
  return home == null
      ? null
      : p.join(
          home,
          '.config',
          'gcloud',
          'application_default_credentials.json',
        );
}

/// Signs in to Google with the Play Developer API scope and returns an HTTP
/// client that sends the access token.
///
/// With a service account file ([serviceAccountFile], or
/// `GOOGLE_APPLICATION_CREDENTIALS`) it signs in as that account. Without one
/// it falls back to Application Default Credentials.
///
/// The private key is masked in the log. Throws a [UserError] if no
/// credentials can be found or the file cannot be used. The caller closes the
/// returned client.
Future<http.Client> connectToGooglePlay(
  LaneContext ctx, {
  String? serviceAccountFile,
}) async {
  final path = playServiceAccountFileFor(ctx, explicit: serviceAccountFile);
  if (path != null) return _viaServiceAccount(ctx, path);

  try {
    return await clientViaApplicationDefaultCredentials(scopes: _scopes);
  } on Object catch (error) {
    ctx.logger.detail('Application Default Credentials failed: $error');
    throw const UserError(
      'No Google credentials found.',
      hint:
          'Point GOOGLE_APPLICATION_CREDENTIALS at a service account JSON '
          'file that has access to your app in Play Console. See $_docs',
    );
  }
}

Future<http.Client> _viaServiceAccount(LaneContext ctx, String path) async {
  final file = File(path);
  if (!file.existsSync()) {
    throw UserError(
      'Service account file not found: $path',
      hint: 'Check the path, or download a new JSON key. See $_docs',
    );
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(file.readAsStringSync());
  } on FormatException catch (error) {
    throw UserError(
      '$path is not valid JSON: ${error.message}',
      hint: 'Download a new JSON key for the service account.',
    );
  }
  if (decoded is! Map<String, dynamic> ||
      decoded['private_key'] is! String ||
      decoded['client_email'] is! String ||
      decoded['client_id'] is! String) {
    throw UserError(
      '$path is not a service account key file.',
      hint:
          'It needs client_email, client_id and private_key. Download a '
          'new JSON key for the service account.',
    );
  }
  ctx.logger.mask(decoded['private_key'] as String);
  return clientViaServiceAccount(
    ServiceAccountCredentials.fromJson(decoded),
    _scopes,
  );
}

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
    final adc = _wellKnownCredentialsFile(ctx.env);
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
