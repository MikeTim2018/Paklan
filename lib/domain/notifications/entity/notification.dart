class NotificationEntity {
  final String id;
  final String userId;
  final String type;
  final String title;
  final String body;
  final String deepLink;
  final String targetType;
  final String targetId;
  final bool read;
  final DateTime createdAt;

  NotificationEntity({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    required this.deepLink,
    required this.targetType,
    required this.targetId,
    required this.read,
    required this.createdAt,
  });
}
