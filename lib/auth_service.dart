import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  // Google Sign-In Logic
  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();

      // 👇 INTHA ORU LINE THAAN MAPLA CHANGE 👇
      // Ithu palaya login a clear pannittu, eppovum account list a popup la kaattum
      await googleSignIn.signOut();

      // 1. Google Sign In trigger aaguthu
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        return null; // User cancel pannitaaru
      }

      // 2. Authentication details edukkurom
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // 3. Credential create pannurom
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 4. Firebase la Sign In pannurom
      return await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      print("Error Mapla: $e");
      return null;
    }
  }

  // Sign Out Logic
  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await FirebaseAuth.instance.signOut();
  }
}
