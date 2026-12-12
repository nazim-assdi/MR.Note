import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseWorkspaceService {
  SupabaseWorkspaceService();

  static const redirectUri = 'mrnote://login-callback/';

  final SupabaseClient _client = Supabase.instance.client;

  String? get email => _client.auth.currentUser?.email;
  bool get isSignedIn => _client.auth.currentUser != null;
  String? get _userId => _client.auth.currentUser?.id;

  /// Opens Google's hosted OAuth flow through Supabase Auth.
  ///
  /// The Google Client Secret stays in Supabase's provider settings and is
  /// never shipped in this public desktop/mobile application.
  Future<void> signInWithGoogle() async {
    final signedIn = Completer<void>();
    final authSubscription = _client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn &&
          state.session != null &&
          !signedIn.isCompleted) {
        signedIn.complete();
      }
    });

    try {
      final launched = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectUri,
        scopes: 'openid email profile',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw StateError('Could not open the Google sign-in page.');
      }

      await signedIn.future.timeout(
        const Duration(minutes: 4),
        onTimeout: () => throw TimeoutException(
          'Google sign-in was not completed. Return to MR. Note after approving access.',
        ),
      );
    } finally {
      await authSubscription.cancel();
    }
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
  }
}
