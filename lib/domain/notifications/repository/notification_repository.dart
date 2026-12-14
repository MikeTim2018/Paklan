import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';

abstract class NotificationRepository {
  Stream<QuerySnapshot<Map<String, dynamic>>> getNotifications();
  Future<Either> markAsRead(String notificationId);
  Future<Either> markAllAsRead();
  Future<Either> getDeepLinkTarget(String targetType, String targetId);
}
