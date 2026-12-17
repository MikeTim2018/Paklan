import 'package:paklan/data/wishlist/source/wishlist_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:paklan/common/helper/navigator/app_navigator.dart';
import 'package:paklan/presentation/auth/pages/signin.dart';
import 'package:paklan/presentation/terms/pages/terms_page.dart';

/// Shows the terms once after login/registration. Once accepted
/// (users/{uid}.termsAcceptedAt) it never appears again, only in the menu.
class TermsGate extends StatefulWidget {
  final Widget child;
  const TermsGate({super.key, required this.child});

  @override
  State<TermsGate> createState() => _TermsGateState();
}

class _TermsGateState extends State<TermsGate> {
  late final DocumentReference<Map<String, dynamic>>? _userRef = () {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null ? null : FirebaseFirestore.instance.collection('users').doc(uid);
  }();
  late final Future<bool> _accepted = _checkAccepted();

  Future<bool> _checkAccepted() async {
    if (_userRef == null) return true;
    try {
      final data = (await _userRef.get()).data();
      return data?['termsAcceptedAt'] != null;
    } catch (_) {
      // Don't lock the user out because of a read failure.
      return true;
    }
  }

  bool _acceptedNow = false;

  Future<void> _accept() async {
    await _userRef!.set({
      'termsAcceptedAt': FieldValue.serverTimestamp(),
      'termsVersion': termsVersion,
    }, SetOptions(merge: true));
    if (mounted) setState(() => _acceptedNow = true);
  }

  Future<void> _decline() async {
    await WishlistService.instance.stop();
    await FirebaseAuth.instance.signOut();
    if (mounted) AppNavigator.pushAndRemove(context, SigninPage());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _accepted,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.data == true || _acceptedNow) return widget.child;
        return TermsPage(onAccept: _accept, onDecline: _decline);
      },
    );
  }
}
