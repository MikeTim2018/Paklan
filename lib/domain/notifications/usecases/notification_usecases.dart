import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:paklan/domain/notifications/repository/notification_repository.dart';
import 'package:paklan/service_locator.dart';

class GetNotificationsUseCase {
  Stream<QuerySnapshot<Map<String, dynamic>>> call() =>
      sl<NotificationRepository>().getNotifications();
}

class MarkNotificationReadUseCase {
  Future<Either> call(String id) => sl<NotificationRepository>().markAsRead(id);
}

class MarkAllNotificationsReadUseCase {
  Future<Either> call() => sl<NotificationRepository>().markAllAsRead();
}

class GetDeepLinkTargetUseCase {
  Future<Either> call(String targetType, String targetId) =>
      sl<NotificationRepository>().getDeepLinkTarget(targetType, targetId);
}
