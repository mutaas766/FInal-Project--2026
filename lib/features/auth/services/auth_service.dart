import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  bool _googleSignInInitialized = false;

  /// Must be called once before any Google sign-in attempt (e.g. in main()
  /// or lazily on first use, as done here). google_sign_in v7 requires
  /// explicit initialization before `authenticate()` can be used.
  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized) return;

    await _googleSignIn.initialize(
      // Web client ID (client_type: 3 in google-services.json) — required
      // on Android for google_sign_in v7 to be able to produce a usable
      // idToken/accessToken pair for Firebase.
      serverClientId:
          '93596798489-ct3pb5cich6vnd7ogqrbccjq5n1v9o26.apps.googleusercontent.com',
    );

    _googleSignInInitialized = true;
  }

  // ==================== EMAIL/PASSWORD ====================

  /// Register with email & password
  Future<User?> register(String email, String password) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException {
      rethrow; // Let caller handle it
    }
  }

  /// Login with email & password
  Future<User?> login(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  /// Reset password
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException {
      rethrow;
    }
  }

  // ==================== GOOGLE SIGN-IN ====================

  /// Sign in with Google
  Future<User?> signInWithGoogle() async {
    try {
      await _ensureGoogleSignInInitialized();

      // v7: authenticate() replaces signIn(). It throws
      // GoogleSignInException (with code GoogleSignInExceptionCode.canceled)
      // instead of returning null when the user cancels.
      final GoogleSignInAccount googleUser =
          await _googleSignIn.authenticate();

      // v7 splits authentication (identity) from authorization (tokens).
      // authentication only carries the idToken now.
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      // Access token for Firebase comes from the authorization client,
      // requesting the scopes you need (email/profile are default scopes).
      final GoogleSignInClientAuthorization? authorization =
          await googleUser.authorizationClient.authorizationForScopes(
        ['email', 'profile'],
      );

      final credential = GoogleAuthProvider.credential(
        accessToken: authorization?.accessToken,
        idToken: googleAuth.idToken,
      );

      final result = await _auth.signInWithCredential(credential);
      return result.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null; // User cancelled — same behavior as old null return
      }
      rethrow;
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  /// Register with Google (same as sign in, just different context)
  Future<User?> registerWithGoogle() async {
    return signInWithGoogle();
  }

  // ==================== SESSION MANAGEMENT ====================

  /// Get current logged in user
  User? getCurrentUser() {
    return _auth.currentUser;
  }

  /// Check if user is logged in
  bool isUserLoggedIn() {
    return _auth.currentUser != null;
  }

  /// Logout from all providers (email & Google)
  Future<void> logout() async {
    try {
      await _auth.signOut();
      await _googleSignIn.signOut(); // Sign out from Google too
    } catch (e) {
      rethrow;
    }
  }

  /// Get current user's email
  String? getCurrentUserEmail() {
    return _auth.currentUser?.email;
  }
}