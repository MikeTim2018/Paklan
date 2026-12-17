import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:paklan/data/auth/models/user.dart';
import 'package:paklan/data/auth/models/user_creation_req.dart';
import 'package:paklan/data/auth/models/user_signin.dart';
import 'package:paklan/data/wishlist/source/wishlist_service.dart';
import 'package:paklan/domain/auth/entity/user.dart';
import 'package:rxdart/rxdart.dart';

abstract class AuthFirebaseService {
  Future<Either> signup(UserCreationReq user);
  Future<Either> getAges();
  Future<Either> signin(UserSigninReq user);
  Future<Either> sendPasswordResetEmail(String email);
  Future<bool> isLoggedIn();
  Stream<Either<dynamic, UserEntity>> getUser();
  Future <void> saveTokenToDatabase(String token);
  Future <void> setupToken();
  Future <Either> logout();
  Future <Either> signInWithGoogle();
  Future <Either> signInWithFacebook();
}

class AuthFirebaseServiceImpl extends AuthFirebaseService{

  @override
  Future<Either> signup(UserCreationReq user) async{
    try {
      var returnedData = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: user.email!,
        password: user.password!);

        await FirebaseFirestore.instance.collection('users').doc(
          returnedData.user!.uid
        ).set(
          {
            'displayName': user.displayName,
            'email': user.email,
            'userId': returnedData.user!.uid
          }
        );
        await setupToken();
        return Right('Signup was Successful!');
    }on FirebaseAuthException catch(e){

      String message = '';
      if (e.code == 'weak-password'){
        message = 'La contraseña debe ser mayor a 6 caracteres.';
      } else if(e.code == 'email-already-in-use'){
        message = 'Una cuenta ya ha sido creada con este Email.';
      }
      else{
        message = "${e.code}: Ocurrió un error porfavor intenta de nuevo.";
      }
      return Left(message);
    }
  }
  
  @override
  Future<Either> getAges() async{
    try{
      var returnedData = await FirebaseFirestore.instance.collection('ages').get();
      List<QueryDocumentSnapshot<Map<String, dynamic>>> returnedListData = returnedData.docs;
      returnedListData.sort((a, b) => a.data()['index'].compareTo(b.data()['index']),);
      return Right(returnedListData);
    }catch(e){
      return Left(
        "Por favor intenta más tarde"
      );
    }
  }
  
  @override
  Future<Either> signin(UserSigninReq user) async{
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: user.email!,
        password: user.password!);
      await setupToken();
      return Right('Signup was Successful!');
    }on FirebaseAuthException catch(e){

      String message = '';
      if (e.code == 'invalid-password' || e.code == 'invalid-credential'){
        message = 'La contraseña ingresada es incorrecta. Intenta de nuevo.';
      } else if(e.code == 'user-not-found'){
        message = 'No se encontró ningún usuario.';
      } else if (e.code == 'invalid-email'){
        message = 'Email ingresado es incorrecto. Intenta de nuevo.';
      }
      else{
        message = "${e.code}: Ocurrió un error porfavor intenta de nuevo.}";
      }
      return Left(message);
    }
  }
  @override
  Future<Either> signInWithGoogle() async {
    try {
      // 1. Trigger the native Google account picker
      final GoogleSignInAccount? googleUser = await GoogleSignIn.instance.authenticate();
      if (googleUser == null) return Left("Se canceló el inicio de sesión con Google.");
  
      // 2. Fetch authentication tokens from the account
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
  
      // 3. Create a brand new credential for Firebase
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
  
      var displayName = googleUser.displayName;
      var email = googleUser.email;
      var photoUrl = googleUser.photoUrl;
  
      // 4. Sign into Firebase with the credential
      final UserCredential userCredential = 
          await FirebaseAuth.instance.signInWithCredential(credential);
  
      // 5. Check if this is their first time signing in
      final bool isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;
  
      if (isNewUser) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .set({
              'displayName': displayName,
              'email': email,
              'userId': userCredential.user!.uid,
              'photoLink': photoUrl,
              'createdAt': FieldValue.serverTimestamp(),
            });
      }
  
      await setupToken();
      return Right("Google Sign-In successful!");
    } catch (e) {
      return Left("Error during Google Sign-In: $e");
    }
  }

  
  @override
  Future<Either> sendPasswordResetEmail(String email) async{
    try{
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email);
      return const Right("La contraseña ha sido enviada al correo registrado!");
    } on FirebaseAuthException catch(e){
      String message = '';
      if (e.code == ''){
        message = "Ha ocurrido un error, Intenta de nuevo!";
      }
      else {
        message = e.toString();
      }
      return Left(message);
    }
  }
  
  @override
  Future<bool> isLoggedIn() async{
    if (FirebaseAuth.instance.currentUser != null){
      await setupToken();
      return true;
    }
    else{
      return false;
    }
  }
  
  @override
  Stream<Either<dynamic, UserEntity>> getUser() {
    return FirebaseAuth.instance.authStateChanges().switchMap((user) {
      if (user == null) {
        // Unauthenticated state
        return Stream.value(Left("El usuario no ha iniciado sesión"));
      }
  
      // 2. Automatically listen to Firestore when a user logs in
      return FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .map((doc) {
            if (doc. exists && doc.data() != null) {
              return Right(UserModel.fromMap(doc.data()!).toEntity());
            }
            return Left("No se encontró el usuario");
          });
    });
  }
  
  @override
  Future<void> saveTokenToDatabase(String token) async{
    var userId = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance
    .collection('users')
    .doc(userId)
    .update({
      'tokens': FieldValue.arrayUnion([token]),
    });
  }
  
  @override
  Future<void> setupToken() async {
    final notificationSettings = await FirebaseMessaging.instance.requestPermission();
    if (notificationSettings.authorizationStatus == AuthorizationStatus.denied || 
        notificationSettings.authorizationStatus ==AuthorizationStatus.notDetermined){
      return;
    }

    // Get the token each time the application loads
    String? token = await FirebaseMessaging.instance.getToken();

    // Save the initial token to the database
    await saveTokenToDatabase(token!);

    // Any time the token refreshes, store this in the database too.
    FirebaseMessaging.instance.onTokenRefresh.listen(saveTokenToDatabase);
  }
  
  @override
  Future<Either> logout() async{
    try{
      await WishlistService.instance.stop();
      await GoogleSignIn.instance.signOut();
      await FacebookAuth.instance.logOut();
      await FirebaseAuth.instance.signOut();
      return Right("Éxito");
    }catch(e){
      return Left(
        "Porfavor intenta más tarde"
      );
    }
  }
  
  @override
  Future<Either> signInWithFacebook() async {
    try {
      final LoginResult fbLogin = await FacebookAuth.instance.login(
        permissions: ['email', 'public_profile'],
      );
      if (fbLogin.status != LoginStatus.success) {
        return Left("Se canceló el inició con Facebook login");
      }
  
      final OAuthCredential fbAuthCred = FacebookAuthProvider.credential(
        fbLogin.accessToken!.tokenString,
      );
      final UserCredential userCredential = 
          await FirebaseAuth.instance.signInWithCredential(fbAuthCred);
  
      // Check if this is the user's very first sign-in
      final bool isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;
  
      if (isNewUser) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .set({
              'displayName': userCredential.user!.displayName,
              'email': userCredential.user!.email,
              'userId': userCredential.user!.uid,
              'photoLink': userCredential.user!.photoURL,
              'createdAt': FieldValue.serverTimestamp(), // Optional: great for tracking new accounts
            });
      }
  
      await setupToken();
      return Right("Éxito");
    } catch (e) {
      return Left("Porfavor intenta más tarde $e");
    }
}

}