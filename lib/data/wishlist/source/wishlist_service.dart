import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:paklan/data/my_posts/source/my_posts_service.dart';

class WishlistItem {
  final String id;
  final PostKind kind;
  final String postId;
  final String name;
  final String imageUrl;
  final String subtitle;
  final String ownerName;

  WishlistItem({
    required this.id,
    required this.kind,
    required this.postId,
    required this.name,
    required this.imageUrl,
    required this.subtitle,
    required this.ownerName,
  });

  factory WishlistItem.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return WishlistItem(
      id: doc.id,
      kind: PostKind.values.firstWhere((k) => k.name == data['kind'], orElse: () => PostKind.sell),
      postId: data['postId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      imageUrl: data['imageUrl'] as String? ?? '',
      subtitle: data['subtitle'] as String? ?? '',
      ownerName: data['ownerName'] as String? ?? '',
    );
  }
}

/// One shared listener keeps every heart in the feed in sync.
class WishlistService {
  WishlistService._();
  static final WishlistService instance = WishlistService._();

  final ValueNotifier<Set<String>> ids = ValueNotifier(<String>{});
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  String? _uid;

  static String docId(PostKind kind, String postId) => '${kind.name}_$postId';

  CollectionReference<Map<String, dynamic>>? get _collection {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users/$uid/wishlist');
  }

  void ensureStarted() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == _uid && _sub != null) return;
    _sub?.cancel();
    _sub = null;
    _uid = uid;
    ids.value = <String>{};
    final collection = _collection;
    if (collection == null) return;
    _sub = collection.snapshots().listen(
      (snap) => ids.value = snap.docs.map((d) => d.id).toSet(),
      onError: (_) {},
    );
  }

  /// Must run before signing out, or the open listener fails with permission-denied.
  Future<void> stop() async {
    final sub = _sub;
    _sub = null;
    _uid = null;
    ids.value = <String>{};
    await sub?.cancel();
  }

  Stream<List<WishlistItem>> watch() {
    final collection = _collection;
    if (collection == null) return const Stream.empty();
    return collection.orderBy('createdAt', descending: true).snapshots().map(
          (snap) => snap.docs.map(WishlistItem.fromDoc).toList(),
        );
  }

  Future<void> add({
    required PostKind kind,
    required String postId,
    required String name,
    required String imageUrl,
    required String subtitle,
    required String ownerName,
  }) {
    return _collection!.doc(docId(kind, postId)).set({
      'kind': kind.name,
      'postId': postId,
      'name': name,
      'imageUrl': imageUrl,
      'subtitle': subtitle,
      'ownerName': ownerName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> remove(String id) => _collection!.doc(id).delete();
}
