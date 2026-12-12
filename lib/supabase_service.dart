import 'package:google_sign_in_all_platforms/google_sign_in_all_platforms.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseWorkspaceService {
  SupabaseWorkspaceService();

  final SupabaseClient _client = Supabase.instance.client;
  GoogleSignIn? _google;

  String? get email => _client.auth.currentUser?.email;
  bool get isSignedIn => _client.auth.currentUser != null;
  String? get _userId => _client.auth.currentUser?.id;

  Future<void> signInWithGoogle({required String clientId, required String clientSecret}) async {
    _google = GoogleSignIn(
      params: GoogleSignInParams(
        clientId: clientId,
        clientSecret: clientSecret.isEmpty ? null : clientSecret,
        redirectPort: 8000,
        scopes: const ['openid', 'profile', 'email'],
      ),
    );
    final credentials = await _google!.signIn();
    if (credentials == null) throw Exception('Google sign-in was cancelled.');
    final idToken = credentials.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Google did not return an ID token. Check your Web OAuth client configuration.');
    }
    await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: credentials.accessToken.isEmpty ? null : credentials.accessToken,
    );
  }

  Future<Map<String, dynamic>?> downloadBackup() async {
    final uid = _userId;
    if (uid == null) throw StateError('Sign in before syncing notes.');
    final row = await _client
        .from('workspace_backups')
        .select('payload, updated_at')
        .eq('user_id', uid)
        .maybeSingle();
    if (row == null) return null;
    final payload = Map<String, dynamic>.from(row['payload'] as Map);
    payload['updatedAt'] = row['updated_at'];
    return payload;
  }

  Future<void> uploadBackup(Map<String, dynamic> payload) async {
    final uid = _userId;
    if (uid == null) throw StateError('Sign in before syncing notes.');
    await _client.from('workspace_backups').upsert({
      'user_id': uid,
      'payload': payload,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  RealtimeChannel watchBackup(Future<void> Function(Map<String, dynamic>?) onChange) {
    final uid = _userId;
    if (uid == null) throw StateError('Sign in before syncing notes.');
    final channel = _client.channel('mr-note-backup-$uid');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'workspace_backups',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            final raw = record['payload'];
            if (raw is Map) {
              final data = Map<String, dynamic>.from(raw);
              data['updatedAt'] = record['updated_at'];
              onChange(data);
            }
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
    await _google?.signOut();
  }
}
