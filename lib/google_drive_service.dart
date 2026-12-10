import 'dart:convert';

import 'package:google_sign_in_all_platforms/google_sign_in_all_platforms.dart';

class GoogleDriveService {
  GoogleDriveService({required this.clientId, required this.clientSecret});

  final String clientId;
  final String clientSecret;
  late final GoogleSignIn _google = GoogleSignIn(
    params: GoogleSignInParams(
      clientId: clientId,
      clientSecret: clientSecret.isEmpty ? null : clientSecret,
      redirectPort: 8000,
      scopes: const [
        'openid',
        'profile',
        'email',
        'https://www.googleapis.com/auth/drive.file',
      ],
    ),
  );

  String? email;
  bool get isConnected => email != null;

  Future<void> connect() async {
    final credentials = await _google.signIn();
    if (credentials == null) {
      throw Exception('Google sign-in was cancelled.');
    }
    final client = await _google.authenticatedClient;
    if (client == null) {
      throw Exception('Could not create an authorized Google client.');
    }
    final response = await client.get(Uri.https('www.googleapis.com', '/oauth2/v2/userinfo'));
    if (response.statusCode >= 400) {
      throw Exception('Google profile request failed (${response.statusCode}).');
    }
    final profile = jsonDecode(response.body) as Map<String, dynamic>;
    email = profile['email'] as String? ?? 'Google account';
  }

  Future<void> disconnect() async {
    await _google.signOut();
    email = null;
  }

  Future<dynamic> _request(String method, Uri uri, {Map<String, String>? headers, String? body}) async {
    final client = await _google.authenticatedClient;
    if (client == null) {
      throw Exception('Google session expired. Connect your account again.');
    }
    final response = switch (method) {
      'GET' => await client.get(uri, headers: headers),
      'POST' => await client.post(uri, headers: headers, body: body),
      'PATCH' => await client.patch(uri, headers: headers, body: body),
      _ => throw UnsupportedError('Unsupported Drive request.'),
    };
    if (response.statusCode >= 400) {
      throw Exception('Google Drive returned ${response.statusCode}: ${response.body}');
    }
    if (response.body.isEmpty) {
      return null;
    }
    return jsonDecode(response.body);
  }

  Future<String> _getFolderId() async {
    const query = "name='MR. Note' and mimeType='application/vnd.google-apps.folder' and trashed=false";
    final result = await _request(
      'GET',
      Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': query,
        'fields': 'files(id,name)',
        'pageSize': '10',
      }),
    ) as Map<String, dynamic>;
    final files = (result['files'] as List<dynamic>? ?? const []);
    if (files.isNotEmpty) {
      return (files.first as Map<String, dynamic>)['id'] as String;
    }
    final created = await _request(
      'POST',
      Uri.https('www.googleapis.com', '/drive/v3/files', {'fields': 'id,name'}),
      headers: const {'content-type': 'application/json'},
      body: jsonEncode({'name': 'MR. Note', 'mimeType': 'application/vnd.google-apps.folder'}),
    ) as Map<String, dynamic>;
    return created['id'] as String;
  }

  Future<Map<String, dynamic>?> downloadBackup() async {
    final folderId = await _getFolderId();
    final query = "name='MR.Note-Backup.json' and '$folderId' in parents and trashed=false";
    final result = await _request(
      'GET',
      Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': query,
        'fields': 'files(id,name)',
        'pageSize': '1',
      }),
    ) as Map<String, dynamic>;
    final files = result['files'] as List<dynamic>? ?? const [];
    if (files.isEmpty) {
      return null;
    }
    final id = (files.first as Map<String, dynamic>)['id'] as String;
    final client = await _google.authenticatedClient;
    if (client == null) {
      throw Exception('Google session expired.');
    }
    final response = await client.get(Uri.https('www.googleapis.com', '/drive/v3/files/$id', {'alt': 'media'}));
    if (response.statusCode >= 400) {
      throw Exception('Could not download Drive backup (${response.statusCode}).');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> uploadBackup(Map<String, dynamic> backup) async {
    final folderId = await _getFolderId();
    final query = "name='MR.Note-Backup.json' and '$folderId' in parents and trashed=false";
    final result = await _request(
      'GET',
      Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': query,
        'fields': 'files(id,name)',
        'pageSize': '1',
      }),
    ) as Map<String, dynamic>;
    final files = result['files'] as List<dynamic>? ?? const [];
    final payload = jsonEncode(backup);
    final client = await _google.authenticatedClient;
    if (client == null) {
      throw Exception('Google session expired.');
    }
    if (files.isEmpty) {
      final created = await _request(
        'POST',
        Uri.https('www.googleapis.com', '/drive/v3/files', {'fields': 'id'}),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode({
          'name': 'MR.Note-Backup.json',
          'mimeType': 'application/json',
          'parents': [folderId],
        }),
      ) as Map<String, dynamic>;
      final id = created['id'] as String;
      final upload = await client.patch(
        Uri.https('www.googleapis.com', '/upload/drive/v3/files/$id', {'uploadType': 'media'}),
        headers: const {'content-type': 'application/json'},
        body: payload,
      );
      if (upload.statusCode >= 400) {
        throw Exception('Drive upload failed (${upload.statusCode}).');
      }
    } else {
      final id = (files.first as Map<String, dynamic>)['id'] as String;
      final upload = await client.patch(
        Uri.https('www.googleapis.com', '/upload/drive/v3/files/$id', {'uploadType': 'media'}),
        headers: const {'content-type': 'application/json'},
        body: payload,
      );
      if (upload.statusCode >= 400) {
        throw Exception('Drive update failed (${upload.statusCode}).');
      }
    }
  }
}
