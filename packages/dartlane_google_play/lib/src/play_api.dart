import 'dart:convert';

import 'package:dartlane_core/dartlane_core.dart';
import 'package:http/http.dart' as http;

const _host = 'https://androidpublisher.googleapis.com';

/// The Play Developer API calls that every Play action shares: opening and
/// discarding an edit, sending JSON and turning an error response into an
/// [ActionFailed] with a hint.
///
/// Internal: not exported from the package.
class PlayApi {
  /// Creates the helper for one app, sending requests through [web].
  const PlayApi(this.web, this.packageName);

  /// An authorized HTTP client. The caller closes it.
  final http.Client web;

  /// The application ID, such as `com.example.app`.
  final String packageName;

  /// The base URL of this app's resources.
  String get app => '$_host/androidpublisher/v3/applications/$packageName';

  /// The base URL for uploads to this app.
  String get uploadApp =>
      '$_host/upload/androidpublisher/v3/applications/$packageName';

  /// Opens an edit and returns its id.
  Future<String> openEdit() async {
    final edit = await json('POST', '$app/edits', {}, 'open an edit');
    final editId = edit['id'] as String?;
    if (editId == null) {
      throw const ActionFailed('Google Play did not return an edit id.');
    }
    return editId;
  }

  /// Deletes an edit. Best effort: the error that led here is the one worth
  /// reporting, so a failure to delete is ignored.
  Future<void> discard(String editId) async {
    try {
      await web.delete(Uri.parse('$app/edits/$editId'));
    } on Object {
      // See above.
    }
  }

  /// Sends a JSON request and returns the decoded JSON response.
  ///
  /// [what] completes "Google Play refused to ..." in the error message. A
  /// request without a [payload] (`GET`, or an action such as `:commit`) sends
  /// no body.
  Future<Map<String, dynamic>> json(
    String method,
    String url,
    Map<String, Object?>? payload,
    String what,
  ) async {
    final request = http.Request(method, Uri.parse(url));
    if (method != 'GET') {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(payload ?? const {});
    }
    final response = await http.Response.fromStream(await web.send(request));
    return decode(response, what);
  }

  /// Returns the JSON body of a successful [response], or throws.
  ///
  /// HTTP 409 throws a [PlayConflict]; every other failure throws an
  /// [ActionFailed] with a hint where one is known.
  Map<String, dynamic> decode(http.Response response, String what) {
    var body = <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } on FormatException {
      // Not JSON; the status code below still decides.
    }
    final status = response.statusCode;
    if (status >= 200 && status < 300) return body;

    final error = body['error'];
    final message = error is Map<String, dynamic>
        ? error['message'] as String?
        : null;
    if (status == 409) throw PlayConflict(what, message);
    throw PlayRequestFailed(
      'Google Play refused to $what (HTTP $status)'
      '${message == null ? '' : ': $message'}.'
      '${_hint(status, message)}',
      status,
    );
  }

  String _hint(int status, String? message) {
    final text = message?.toLowerCase() ?? '';
    if (text.contains('draft')) {
      return ' Hint: an app that is still a draft only accepts '
          'status draft; finish setting up the app in Play Console.';
    }
    if (status == 403) {
      return ' Hint: invite the service account under Play Console > Users '
          'and permissions with release access to this app.';
    }
    if (status == 404) {
      return ' Hint: check the package name, and that the app exists in Play '
          'Console with at least one manual upload.';
    }
    if (text.contains('version code') && text.contains('used')) {
      return ' Hint: the versionCode must be higher than every earlier '
          'upload.';
    }
    return '';
  }
}

/// A Google Play request that failed with an HTTP error.
class PlayRequestFailed extends ActionFailed {
  /// Creates the error for a response with [statusCode].
  PlayRequestFailed(super.message, this.statusCode);

  /// The HTTP status code of the response.
  final int statusCode;
}

/// HTTP 409: the edit conflicts with another one; committing again may work.
class PlayConflict extends ActionFailed {
  /// Creates the error.
  PlayConflict(String what, String? message)
    : super(
        'Google Play refused to $what (HTTP 409)'
        '${message == null ? '' : ': $message'}.',
      );
}

final _packageName = RegExp(
  r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$',
);

/// Throws a [UserError] unless [name] looks like an application ID.
void validatePlayPackageName(String name) {
  if (!_packageName.hasMatch(name)) {
    throw UserError(
      'Invalid package name "$name".',
      hint: 'It looks like com.example.app and is the application ID.',
    );
  }
}
