import 'dart:convert';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:dartlane_firebase/src/firebase_credentials.dart';
import 'package:http/http.dart' as http;

/// The App Distribution API host.
const String firebaseHost = 'https://firebaseappdistribution.googleapis.com';

/// `projects/<project number>/apps/<app id>`, from the app ID, which holds the
/// project number as its second part.
///
/// Throws a [UserError] if [app] is not a Firebase app ID.
String firebaseAppName(String app) {
  final parts = app.split(':');
  if (parts.length != 4 || int.tryParse(parts[1]) == null) {
    throw UserError(
      'Invalid Firebase app ID "$app".',
      hint:
          'It looks like 1:1234567890:android:abc123 and is in the '
          'Firebase console under Project settings.',
    );
  }
  return 'projects/${parts[1]}/apps/$app';
}

/// A Firebase request that failed with an HTTP error.
class FirebaseRequestFailed extends ActionFailed {
  /// Creates the error for a response with [statusCode].
  FirebaseRequestFailed(super.message, this.statusCode);

  /// The HTTP status code of the response.
  final int statusCode;
}

/// The JSON body of [response], or an `ActionFailed` saying Firebase refused to
/// [what] when the status is not a success.
Map<String, dynamic> decodeFirebaseResponse(
  http.Response response,
  String what,
) {
  var body = <String, dynamic>{};
  try {
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) body = decoded;
  } on FormatException {
    // Not JSON; the status code below still decides.
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    final error = body['error'];
    final message = error is Map<String, dynamic> ? error['message'] : null;
    throw FirebaseRequestFailed(
      'Firebase refused to $what (HTTP ${response.statusCode})'
      '${message == null ? '' : ': $message'}.',
      response.statusCode,
    );
  }
  return body;
}

/// `projects/<project number>`, for project-level endpoints such as testers.
///
/// Throws a [UserError] if [project] is not a project number.
String firebaseProjectName(String project) {
  if (int.tryParse(project) == null) {
    throw UserError(
      'Invalid Firebase project number "$project".',
      hint:
          'It is the number in Project settings, and the second part of the '
          'app ID: 1:1234567890:android:abc123 is project 1234567890.',
    );
  }
  return 'projects/$project';
}

/// Sends [payload] as JSON with [method] to [url] and returns the decoded
/// reply. Throws an `ActionFailed` saying Firebase refused to [what] when the
/// status is not a success.
Future<Map<String, dynamic>> sendFirebaseJson(
  http.Client web,
  String method,
  String url,
  Map<String, Object?> payload,
  String what,
) async {
  final request = http.Request(method, Uri.parse(url));
  if (method != 'GET' && method != 'DELETE') {
    request
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(payload);
  }
  final response = await http.Response.fromStream(await web.send(request));
  return decodeFirebaseResponse(response, what);
}

/// Signs in (unless [client] is given), runs [body] with the HTTP client and
/// closes the client afterwards if it was created here.
Future<T> withFirebaseClient<T>(
  LaneContext ctx,
  http.Client? client,
  String? serviceAccountFile,
  Future<T> Function(http.Client web) body,
) async {
  final owned = client == null;
  final web =
      client ??
      await connectToFirebase(ctx, serviceAccountFile: serviceAccountFile);
  try {
    return await body(web);
  } finally {
    if (owned) web.close();
  }
}
