import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:paklan/data/notifications/source/notification_service.dart';
import 'package:paklan/domain/notifications/repository/notification_repository.dart';
import 'package:paklan/service_locator.dart';

class NotificationRepositoryImpl extends NotificationRepository {
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> getNotifications() =>
      sl<NotificationService>().getNotifications();

  @override
  Future<Either> markAsRead(String notificationId) =>
      sl<NotificationService>().markAsRead(notificationId);

  @override
  Future<Either> markAllAsRead() => sl<NotificationService>().markAllAsRead();

  @override
  Future<Either> getDeepLinkTarget(String targetType, String targetId) =>
      sl<NotificationService>().getDeepLinkTarget(targetType, targetId);
}
