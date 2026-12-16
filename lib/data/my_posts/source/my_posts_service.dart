import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum PostKind { sell, iso, trade }

extension PostKindX on PostKind {
  String get collection => switch (this) {
        PostKind.sell => 'SellPosts',
        PostKind.iso => 'ISOPosts',
        PostKind.trade => 'ExchangePosts',
      };

  String get ownerField => this == PostKind.iso ? 'buyerId' : 'sellerId';

  String get label => switch (this) {
        PostKind.sell => 'Venta',
        PostKind.iso => 'Compra',
        PostKind.trade => 'Trueque',
      };
}

class MyPost {
  final String id;
  final PostKind kind;
  final Map<String, dynamic> data;

  MyPost(this.id, this.kind, this.data);

  String get name => data['name'] as String? ?? '';
  String get details => data['details'] as String? ?? '';
  String get status => data['status'] as String? ?? '';
  String get typeOfProduct => data['typeOfProduct'] as String? ?? 'Original';
  String get typeOfDeal => data['typeOfDeal'] as String? ?? 'Envío';
  List<String> get imageUrls => List<String>.from(data['imageUrls'] ?? const []);
  List<String> get exchangeProducts => List<String>.from(data['exchangeProducts'] ?? const []);

  /// Price (sell) or reward (ISO) as stored; empty when not set.
  String get amount {
    final value = (kind == PostKind.sell ? data['price'] : data['reward']) as String? ?? '';
    return value == '????' ? '' : value;
  }

  DateTime get sortDate =>
      (data['expirationDate'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
}

class MyPostsException implements Exception {
  final String message;
  MyPostsException(this.message);

  @override
  String toString() => message;
}

class MyPostsService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Stream<List<MyPost>> watch(PostKind kind) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseFirestore.instance
        .collection(kind.collection)
        .where(kind.ownerField, isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final posts = snap.docs.map((d) => MyPost(d.id, kind, d.data())).toList();
      posts.sort((a, b) => b.sortDate.compareTo(a.sortDate));
      return posts;
    });
  }

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    try {
      final result = await _functions.httpsCallable(name).call(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw MyPostsException(e.message ?? 'Ocurrió un error, intenta de nuevo.');
    }
  }

  /// Post id -> true when it has an accepted/confirmed deal (no edit or delete).
  Future<Map<String, bool>> lockState(PostKind kind) async {
    final result = await _call('get_my_posts_lock_state', {'type': kind.name});
    return Map<String, bool>.from(result['locked'] as Map);
  }

  Future<void> update(MyPost post, Map<String, dynamic> fields) =>
      _call('update_my_post', {'type': post.kind.name, 'postId': post.id, 'fields': fields});

  Future<void> delete(MyPost post) =>
      _call('delete_my_post', {'type': post.kind.name, 'postId': post.id});
}
