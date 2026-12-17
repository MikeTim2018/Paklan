import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/fulfillment/fulfillment_service.dart';
import 'package:paklan/presentation/fulfillment/shipments_section.dart';

/// Live package tracking (status and checkpoints) of one shipment direction.
/// Polls the carrier when opened if the last check is stale, and on demand.
class TrackingTimeline extends StatefulWidget {
  final String kind;
  final String transactionId;
  final String shipment;
  final String direction; // 'inbound' (to the Centro) | 'outbound' (to the receiver)
  final String title;
  const TrackingTimeline({
    super.key,
    required this.kind,
    required this.transactionId,
    required this.shipment,
    required this.direction,
    required this.title,
  });

  @override
  State<TrackingTimeline> createState() => _TrackingTimelineState();
}

class _TrackingTimelineState extends State<TrackingTimeline> {
  static const _staleAfter = Duration(minutes: 10);
  final FulfillmentService _service = FulfillmentService();
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream;
  bool _refreshing = false;
  bool _autoRefreshed = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    final id = ShipmentTracking.docId(widget.kind, widget.transactionId, widget.shipment, widget.direction);
    _stream = FirebaseFirestore.instance.collection('shipmentTracking').doc(id).snapshots();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await _service.refreshTracking(widget.kind, widget.transactionId, widget.shipment, widget.direction);
    } catch (_) {
      // The cached status stays visible; the scheduler keeps polling.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _autoRefresh(ShipmentTracking track) {
    if (_autoRefreshed || !track.active || track.unavailable) return;
    _autoRefreshed = true;
    final last = track.lastCheckedAt;
    if (last == null || DateTime.now().difference(last) > _staleAfter) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
  }

  Color _color(ShipmentTracking track) {
    if (track.isDelivered) return Colors.green;
    if (track.hasProblem) return Colors.redAccent;
    return AppColors.primaryButton;
  }

  String _format(DateTime? date) => date == null ? '' : DateFormat('dd/MM/yy HH:mm').format(date.toLocal());

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        if (snapshot.hasError || data == null) return const SizedBox.shrink();
        final track = ShipmentTracking.fromMap(data);
        _autoRefresh(track);
        final color = _color(track);
        final shown = _expanded ? track.events : track.events.take(3).toList();
        return Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(track.isDelivered ? Icons.check_circle : Icons.local_shipping, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold))),
                if (track.active && !track.unavailable)
                  _refreshing
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : InkWell(
                          onTap: _refresh,
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(Icons.refresh, size: 20, color: AppColors.primaryButton),
                          ),
                        ),
              ]),
              const SizedBox(height: 4),
              Text('${track.carrier} · ${track.trackingNumber}', style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 6),
              if (track.unavailable)
                const Text(
                  'No pudimos rastrear este paquete automáticamente. Paklan confirmará su estado manualmente.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                )
              else ...[
                Text(track.statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
                if (track.message.isNotEmpty) Text(track.message, style: const TextStyle(fontSize: 13)),
                if (track.estimatedDelivery.isNotEmpty && !track.isDelivered)
                  Text('Entrega estimada: ${track.estimatedDelivery}',
                      style: const TextStyle(fontSize: 13, color: Colors.black54)),
              ],
              if (track.imageUrl.isNotEmpty) ...[
                const SizedBox(height: 8),
                MediaGrid(media: [ShipmentMedia(url: track.imageUrl, type: 'image')]),
              ],
              if (shown.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (var i = 0; i < shown.length; i++)
                  _Event(event: shown[i], first: i == 0, last: i == shown.length - 1, color: color, format: _format),
                if (track.events.length > 3)
                  TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(_expanded ? 'Ver menos' : 'Ver historial completo'),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Event extends StatelessWidget {
  final TrackingEvent event;
  final bool first;
  final bool last;
  final Color color;
  final String Function(DateTime?) format;
  const _Event({
    required this.event,
    required this.first,
    required this.last,
    required this.color,
    required this.format,
  });

  @override
  Widget build(BuildContext context) {
    final place = event.location.isNotEmpty ? ' · ${event.location}' : '';
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 20,
          child: Column(children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(shape: BoxShape.circle, color: first ? color : Colors.grey.shade400),
            ),
            if (!last) Expanded(child: Container(width: 2, color: Colors.grey.shade300)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(event.message, style: TextStyle(fontSize: 13, fontWeight: first ? FontWeight.w600 : null)),
              Text('${format(event.date)}$place', style: const TextStyle(fontSize: 11, color: Colors.black54)),
            ]),
          ),
        ),
      ]),
    );
  }
}
