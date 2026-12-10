import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in_all_platforms/google_sign_in_all_platforms.dart';

class FirebaseWorkspaceService {
  FirebaseWorkspaceService({
    required this.apiKey,
    required this.appId,
    required this.projectId,
    required this.messagingSenderId,
    required this.googleClientId,
    required this.googleClientSecret,
  });

  final String apiKey;
  final String appId;
  final String projectId;
  final String messagingSenderId;
  final String googleClientId;
  final String googleClientSecret;

  static const _appName = 'mr-note-workspace';
  FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;
  GoogleSignIn? _google;

  String? get email => _auth?.currentUser?.email;
  bool get isSignedIn => _auth?.currentUser != null;

  Future<String?> restoreSession() async {
    final auth = _auth;
    if (auth == null) return null;
    await auth.authStateChanges().first;
    return email;
  }

  Future<void> initialize() async {
    FirebaseApp app;
    final existing = Firebase.apps.where((item) => item.name == _appName);
    if (existing.isNotEmpty) {
      app = existing.first;
    } else {
      app = await Firebase.initializeApp(
        name: _appName,
        options: FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: messagingSenderId,
          projectId: projectId,
        ),
      );
    }
    _auth = FirebaseAuth.instanceFor(app: app);
    _firestore = FirebaseFirestore.instanceFor(app: app);
  }

  Future<String> signInWithGoogle() async {
    final auth = _auth;
    if (auth == null) {
      throw StateError('Firebase is not configured yet.');
    }
    _google ??= GoogleSignIn(
      params: GoogleSignInParams(
        clientId: googleClientId,
        clientSecret: googleClientSecret.isEmpty ? null : googleClientSecret,
        scopes: const ['openid', 'profile', 'email'],
      ),
    );
    final googleCredentials = await _google!.signIn();
    if (googleCredentials == null) {
      throw Exception('Google sign-in was cancelled.');
    }
    if (googleCredentials.accessToken.isEmpty &&
        (googleCredentials.idToken == null || googleCredentials.idToken!.isEmpty)) {
      throw Exception('Google did not return an authentication token.');
    }
    final credential = GoogleAuthProvider.credential(
      accessToken: googleCredentials.accessToken.isEmpty
          ? null
          : googleCredentials.accessToken,
      idToken: googleCredentials.idToken,
    );
    final result = await auth.signInWithCredential(credential);
    return result.user?.email ?? 'Google account';
  }

  Future<Map<String, dynamic>?> downloadBackup() async {
    final user = _auth?.currentUser;
    final firestore = _firestore;
    if (user == null || firestore == null) {
      throw StateError('Sign in before syncing notes.');
    }
    final snapshot = await firestore
        .collection('users')
        .doc(user.uid)
        .collection('backups')
        .doc('main')
        .get();
    return snapshot.data();
  }

  Future<void> uploadBackup(Map<String, dynamic> payload) async {
    final user = _auth?.currentUser;
    final firestore = _firestore;
    if (user == null || firestore == null) {
      throw StateError('Sign in before syncing notes.');
    }
    await firestore
        .collection('users')
        .doc(user.uid)
        .collection('backups')
        .doc('main')
        .set({
      ...payload,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> signOut() async {
    await _auth?.signOut();
    await _google?.signOut();
  }
}
