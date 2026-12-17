import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class FulfillmentException implements Exception {
  final String message;
  FulfillmentException(this.message);

  @override
  String toString() => message;
}

class ShipmentMedia {
  final String url;
  final String type;
  const ShipmentMedia({required this.url, required this.type});

  bool get isVideo => type == 'video';

  factory ShipmentMedia.fromMap(Map map) =>
      ShipmentMedia(url: (map['url'] ?? '').toString(), type: (map['type'] ?? 'image').toString());
}

class TrackingEvent {
  final String time;
  final String message;
  final String location;
  final String status;
  const TrackingEvent({required this.time, required this.message, this.location = '', this.status = ''});

  factory TrackingEvent.fromMap(Map map) => TrackingEvent(
        time: (map['time'] ?? '').toString(),
        message: (map['message'] ?? '').toString(),
        location: (map['location'] ?? '').toString(),
        status: (map['status'] ?? '').toString(),
      );

  DateTime? get date => DateTime.tryParse(time);
}

/// Automatic carrier tracking of one package (shipmentTracking/{id}, written by functions).
class ShipmentTracking {
  final String carrier;
  final String trackingNumber;
  final String status;
  final String message;
  final String estimatedDelivery;
  final String imageUrl;
  final bool active;
  final bool unavailable;
  final List<TrackingEvent> events;
  final DateTime? lastCheckedAt;

  const ShipmentTracking({
    required this.carrier,
    required this.trackingNumber,
    required this.status,
    this.message = '',
    this.estimatedDelivery = '',
    this.imageUrl = '',
    this.active = true,
    this.unavailable = false,
    this.events = const [],
    this.lastCheckedAt,
  });

  factory ShipmentTracking.fromMap(Map<String, dynamic> map) => ShipmentTracking(
        carrier: (map['carrier'] ?? '').toString(),
        trackingNumber: (map['trackingNumber'] ?? '').toString(),
        status: (map['status'] ?? 'pending').toString(),
        message: (map['message'] ?? '').toString(),
        estimatedDelivery: (map['estimatedDelivery'] ?? '').toString(),
        imageUrl: (map['imageUrl'] ?? '').toString(),
        active: map['active'] != false,
        unavailable: map['unavailable'] == true,
        events: [
          for (final item in (map['checkpoints'] is List ? map['checkpoints'] as List : const []))
            if (item is Map) TrackingEvent.fromMap(item),
        ],
        lastCheckedAt: map['lastCheckedAt'] is Timestamp ? (map['lastCheckedAt'] as Timestamp).toDate() : null,
      );

  static String docId(String kind, String transactionId, String shipment, String direction) =>
      '${kind}_${transactionId}_${shipment}_$direction';

  static const statusLabels = {
    'pending': 'Guía registrada',
    'info_received': 'Guía generada',
    'in_transit': 'En tránsito',
    'out_for_delivery': 'En reparto',
    'attempt_failed': 'Intento de entrega fallido',
    'available_for_pickup': 'Disponible para recoger',
    'delivered': 'Entregado',
    'exception': 'Incidencia en el envío',
    'expired': 'Sin movimientos',
  };

  String get statusLabel => statusLabels[status] ?? status;
  bool get isDelivered => status == 'delivered';
  bool get hasProblem => const ['attempt_failed', 'exception', 'expired'].contains(status);
}

/// Shipment of one product towards the Centro de verificación Paklan and from there to its receiver.
class Shipment {
  final String key;
  final String stage;
  final String senderId;
  final String receiverId;
  final String guideCarrier;
  final String guideTracking;
  final String guideUrl;
  final List<ShipmentMedia> media;
  final String mediaNote;
  final String rejectionReason;
  final String outboundCarrier;
  final String outboundTracking;

  const Shipment({
    required this.key,
    required this.stage,
    required this.senderId,
    required this.receiverId,
    this.guideCarrier = '',
    this.guideTracking = '',
    this.guideUrl = '',
    this.media = const [],
    this.mediaNote = '',
    this.rejectionReason = '',
    this.outboundCarrier = '',
    this.outboundTracking = '',
  });

  factory Shipment.fromMap(String key, Map map) {
    final guide = map['guide'] is Map ? map['guide'] as Map : const {};
    final outbound = map['outbound'] is Map ? map['outbound'] as Map : const {};
    final rejection = map['rejection'] is Map ? map['rejection'] as Map : const {};
    return Shipment(
      key: key,
      stage: (map['stage'] ?? 'awaiting_guide').toString(),
      senderId: (map['senderId'] ?? '').toString(),
      receiverId: (map['receiverId'] ?? '').toString(),
      guideCarrier: (guide['carrier'] ?? '').toString(),
      guideTracking: (guide['trackingNumber'] ?? '').toString(),
      guideUrl: (guide['labelUrl'] ?? '').toString(),
      media: [
        for (final item in (map['media'] is List ? map['media'] as List : const []))
          if (item is Map) ShipmentMedia.fromMap(item),
      ],
      mediaNote: (map['mediaNote'] ?? '').toString(),
      rejectionReason: (rejection['reason'] ?? '').toString(),
      outboundCarrier: (outbound['carrier'] ?? '').toString(),
      outboundTracking: (outbound['trackingNumber'] ?? '').toString(),
    );
  }

  static Map<String, Shipment> parseAll(dynamic raw) {
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.value is Map) entry.key.toString(): Shipment.fromMap(entry.key.toString(), entry.value as Map),
    };
  }

  static const stageLabels = {
    'awaiting_guide': 'Esperando guía prepagada',
    'awaiting_shipment': 'Esperando envío al Centro',
    'in_transit_to_center': 'En camino al Centro',
    'at_center': 'En revisión en el Centro',
    'awaiting_receiver_approval': 'Esperando visto bueno',
    'receiver_rejected': 'Visto bueno rechazado',
    'approved': 'Aprobado, listo para liberar',
    'shipped_to_receiver': 'Enviado al comprador',
    'delivered': 'Entregado',
  };

  String get stageLabel => stageLabels[stage] ?? stage;
}

class FulfillmentService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    try {
      final result = await _functions.httpsCallable(name).call(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw FulfillmentException(e.message ?? 'Ocurrió un error, intenta de nuevo.');
    }
  }

  // Participants

  /// Asks the server to poll the carrier now; it ignores calls made right after the previous check.
  Future<void> refreshTracking(String kind, String transactionId, String shipment, String direction) =>
      _call('refresh_shipment_tracking',
          {'kind': kind, 'transactionId': transactionId, 'shipment': shipment, 'direction': direction});

  Future<void> markShipped(String kind, String transactionId, String shipment) =>
      _call('fulfillment_mark_shipped', {'kind': kind, 'transactionId': transactionId, 'shipment': shipment});

  Future<void> review(String kind, String transactionId, String shipment, {required bool approve, String? reason}) =>
      _call('fulfillment_review', {
        'kind': kind,
        'transactionId': transactionId,
        'shipment': shipment,
        'approve': approve,
        if (reason != null) 'reason': reason,
      });

  // Administración

  Future<void> _adminUpdate(String kind, String transactionId, String shipment, String action,
          [Map<String, dynamic> extra = const {}]) =>
      _call('admin_update_shipment', {
        'kind': kind,
        'transactionId': transactionId,
        'shipment': shipment,
        'action': action,
        ...extra,
      });

  Future<void> attachGuide(String kind, String transactionId, String shipment,
          {required String carrier, required String trackingNumber, required String labelUrl, String? labelPath}) =>
      _adminUpdate(kind, transactionId, shipment, 'attach_guide', {
        'carrier': carrier,
        'trackingNumber': trackingNumber,
        'labelUrl': labelUrl,
        if (labelPath != null) 'labelPath': labelPath,
      });

  Future<void> markReceived(String kind, String transactionId, String shipment) =>
      _adminUpdate(kind, transactionId, shipment, 'mark_received');

  Future<void> submitMedia(String kind, String transactionId, String shipment,
          {required List<Map<String, String>> media, String? note}) =>
      _adminUpdate(kind, transactionId, shipment, 'submit_media', {
        'media': media,
        if (note != null && note.isNotEmpty) 'note': note,
      });

  Future<void> shipOutbound(String kind, String transactionId, String shipment,
          {required String carrier, required String trackingNumber, String? imageUrl}) =>
      _adminUpdate(kind, transactionId, shipment, 'ship_outbound', {
        'carrier': carrier,
        'trackingNumber': trackingNumber,
        if (imageUrl != null) 'imageUrl': imageUrl,
      });

  /// Only accepted while the package has no automatic tracking; otherwise the carrier completes the delivery.
  Future<void> markDelivered(String kind, String transactionId, String shipment, {required String note}) =>
      _adminUpdate(kind, transactionId, shipment, 'mark_delivered', {'note': note});

  Future<void> cancelTransaction(String kind, String transactionId, String comment, {bool fullRefund = false}) =>
      _call('admin_cancel_transaction', {
        'kind': kind,
        'transactionId': transactionId,
        'comment': comment,
        'fullRefund': fullRefund,
      });

  static const _contentTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'gif': 'image/gif',
    'pdf': 'application/pdf',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'm4v': 'video/x-m4v',
    'avi': 'video/x-msvideo',
    'webm': 'video/webm',
    '3gp': 'video/3gpp',
    'mkv': 'video/x-matroska',
  };

  /// Uploads a file to Storage (staff only) through a server-issued upload session
  /// and returns its download URL and path.
  Future<({String url, String path})> upload({
    required String folder,
    required String kind,
    required String transactionId,
    required File file,
    required String fileName,
  }) async {
    final extension = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    final contentType = _contentTypes[extension] ?? 'application/octet-stream';
    final session = await _call('admin_create_upload', {
      'folder': folder,
      'kind': kind,
      'transactionId': transactionId,
      'fileName': fileName,
      'contentType': contentType,
    });

    final client = HttpClient();
    try {
      final request = await client.putUrl(Uri.parse(session['uploadUrl'] as String));
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      request.contentLength = await file.length();
      await request.addStream(file.openRead());
      final response = await request.close();
      await response.drain<void>();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw FulfillmentException('No se pudo subir el archivo (código ${response.statusCode}).');
      }
    } on FulfillmentException {
      rethrow;
    } on IOException {
      throw FulfillmentException('No se pudo subir el archivo. Revisa tu conexión e intenta de nuevo.');
    } finally {
      client.close();
    }
    return (url: session['url'] as String, path: session['path'] as String);
  }
}
