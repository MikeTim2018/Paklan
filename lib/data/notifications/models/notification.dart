import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:paklan/domain/notifications/entity/notification.dart';

class NotificationModel {
  final String id;
  final Map<String, dynamic> map;

  NotificationModel(this.id, this.map);

  factory NotificationModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) =>
      NotificationModel(doc.id, doc.data() ?? {});

  NotificationEntity toEntity() {
    final deepLink = map['deepLink'] as String? ?? '';
    final uri = Uri.tryParse(deepLink);
    return NotificationEntity(
      id: id,
      userId: map['userId'] ?? '',
      type: map['type'] ?? '',
      title: map['title'] ?? 'Notificación',
      body: map['body'] ?? '',
      deepLink: deepLink,
      targetType: map['targetType'] ?? uri?.host ?? '',
      targetId: map['targetId'] ??
          ((uri != null && uri.pathSegments.isNotEmpty) ? uri.pathSegments.first : ''),
      read: map['read'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
