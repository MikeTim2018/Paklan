import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract class NotificationService {
  Stream<QuerySnapshot<Map<String, dynamic>>> getNotifications();
  Future<Either> markAsRead(String notificationId);
  Future<Either> markAllAsRead();
  Future<Either> getDeepLinkTarget(String targetType, String targetId);
}

class NotificationServiceImpl extends NotificationService {
  static const _collections = {
    'sell': 'SellPosts',
    'iso': 'ISOPosts',
    'exchange': 'ExchangePosts',
    'transaction': 'transactions',
    'trade': 'TransactionTrade',
  };

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getNotifications() {
    return FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
        .snapshots();
  }

  @override
  Future<Either> markAsRead(String notificationId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .update({'read': true});
      return const Right('Read');
    } catch (e) {
      return Left(e.toString());
    }
  }

  @override
  Future<Either> markAllAsRead() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final snap = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: uid)
          .where('read', isEqualTo: false)
          .get();
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'read': true});
      }
      if (uid != null) {
        batch.set(FirebaseFirestore.instance.collection('users').doc(uid),
            {'notificationNumber': 0}, SetOptions(merge: true));
      }
      await batch.commit();
      return const Right('All read');
    } catch (e) {
      return Left(e.toString());
    }
  }

  @override
  Future<Either> getDeepLinkTarget(String targetType, String targetId) async {
    try {
      final collection = _collections[targetType];
      if (collection == null || targetId.isEmpty) {
        return const Left('Destino no disponible');
      }
      final doc = await FirebaseFirestore.instance.collection(collection).doc(targetId).get();
      if (!doc.exists) return const Left('El contenido ya no está disponible');
      return Right({...doc.data()!, 'transactionId': doc.id});
    } catch (e) {
      return Left(e.toString());
    }
  }
}
