import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/addresses/address_service.dart';
import 'package:paklan/data/fulfillment/fulfillment_service.dart';
import 'package:paklan/presentation/addresses/widgets/address_card.dart';
import 'package:paklan/presentation/fulfillment/tracking_timeline.dart';
import 'package:url_launcher/url_launcher.dart';

const _stageOrder = [
  'awaiting_guide',
  'awaiting_shipment',
  'in_transit_to_center',
  'at_center',
  'awaiting_receiver_approval',
  'approved',
  'shipped_to_receiver',
  'delivered',
];

Future<void> openExternal(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo abrir el archivo'), behavior: SnackBarBehavior.floating),
    );
  }
}

/// Grid of verification photos/videos. Images open full screen, videos open externally.
class MediaGrid extends StatelessWidget {
  final List<ShipmentMedia> media;
  const MediaGrid({super.key, required this.media});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in media)
          GestureDetector(
            onTap: () {
              if (item.isVideo) {
                openExternal(context, item.url);
              } else {
                showDialog(
                  context: context,
                  barrierColor: Colors.black87,
                  builder: (_) => GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: InteractiveViewer(child: Center(child: Image.network(item.url))),
                  ),
                );
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 92,
                height: 92,
                child: item.isVideo
                    ? Container(
                        color: Colors.black87,
                        child: const Icon(Icons.play_circle_fill, color: Colors.white, size: 40),
                      )
                    : Image.network(
                        item.url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Shows the Centro de verificación Paklan shipments of a deal or trade, if it has any.
class ShipmentsSection extends StatelessWidget {
  final String kind; // 'deal' | 'trade'
  final String transactionId;
  final String currentUserId;
  const ShipmentsSection({
    super.key,
    required this.kind,
    required this.transactionId,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final collection = kind == 'deal' ? 'transactions' : 'TransactionTrade';
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection(collection).doc(transactionId).snapshots(),
      builder: (context, snapshot) {
        final shipments = Shipment.parseAll(snapshot.data?.data()?['shipments']);
        final mine = shipments.values
            .where((s) => s.senderId == currentUserId || s.receiverId == currentUserId)
            .toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        if (mine.isEmpty) return const SizedBox.shrink();
        return Column(
          children: [
            for (final shipment in mine)
              ShipmentCard(
                kind: kind,
                transactionId: transactionId,
                shipment: shipment,
                currentUserId: currentUserId,
                showTitle: kind == 'trade',
              ),
            if (mine.any((s) => s.receiverId == currentUserId))
              DeliveryAddressCard(transactionId: transactionId, userId: currentUserId),
          ],
        );
      },
    );
  }
}

/// The address the user chose for receiving; Firestore rules only let its owner read it.
class DeliveryAddressCard extends StatelessWidget {
  final String transactionId;
  final String userId;
  const DeliveryAddressCard({super.key, required this.transactionId, required this.userId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('shippingAddresses').doc('${transactionId}_$userId').get(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        if (data == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Dirección de entrega', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Text(
                'Tu producto se enviará aquí. Solo tú puedes ver esta dirección.',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
              AddressCard(address: UserAddress.fromMap('', data)),
            ],
          ),
        );
      },
    );
  }
}

class ShipmentCard extends StatefulWidget {
  final String kind;
  final String transactionId;
  final Shipment shipment;
  final String currentUserId;
  final bool showTitle;
  const ShipmentCard({
    super.key,
    required this.kind,
    required this.transactionId,
    required this.shipment,
    required this.currentUserId,
    this.showTitle = false,
  });

  @override
  State<ShipmentCard> createState() => _ShipmentCardState();
}

class _ShipmentCardState extends State<ShipmentCard> {
  final FulfillmentService _service = FulfillmentService();
  bool _busy = false;

  Shipment get _s => widget.shipment;
  bool get _isSender => _s.senderId == widget.currentUserId;
  bool get _isReceiver => _s.receiverId == widget.currentUserId;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } on FulfillmentException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message), behavior: SnackBarBehavior.floating));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Ocurrió un error, intenta de nuevo'),
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markShipped() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar envío'),
        content: const Text('¿Ya entregaste el paquete a la paquetería con la guía prepagada?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Todavía no')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Sí, ya lo envié')),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => _service.markShipped(widget.kind, widget.transactionId, _s.key));
    }
  }

  Future<void> _approve() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Dar visto bueno'),
        content: const Text(
          'Al aprobar confirmas que el producto de las fotos y videos coincide con lo acordado. '
          'Paklan liberará el trato y te lo enviará.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Aprobar')),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() => _service.review(widget.kind, widget.transactionId, _s.key, approve: true));
    }
  }

  Future<void> _reject() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rechazar producto'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(
            hintText: 'Explica qué no coincide con lo acordado',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          TextButton(
            onPressed: () {
              if (controller.text.trim().length >= 5) Navigator.pop(dialogContext, controller.text.trim());
            },
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 500), controller.dispose); // the dialog is still animating out
    if (reason != null) {
      await _run(() => _service.review(widget.kind, widget.transactionId, _s.key, approve: false, reason: reason));
    }
  }

  String get _message {
    final other = widget.kind == 'trade' ? 'la otra parte' : 'el vendedor';
    switch (_s.stage) {
      case 'awaiting_guide':
        return _isSender
            ? 'Paklan está preparando tu guía prepagada. Te avisaremos en cuanto esté lista.'
            : 'Paklan está preparando la guía para que $other envíe el producto al Centro de verificación.';
      case 'awaiting_shipment':
        return _isSender
            ? 'Descarga tu guía prepagada, pega la etiqueta en el paquete y entrégalo a la paquetería. El rastreo se actualiza solo en cuanto la paquetería lo recoja.'
            : 'Esperando a que $other envíe el producto al Centro de verificación Paklan.';
      case 'in_transit_to_center':
        return 'El producto va en camino al Centro de verificación Paklan. Puedes seguirlo en el rastreo.';
      case 'at_center':
        return 'El producto llegó al Centro de verificación Paklan y está siendo revisado.';
      case 'awaiting_receiver_approval':
        return _isReceiver
            ? 'Paklan revisó el producto. Revisa las fotos y videos y confirma si es lo que acordaste.'
            : 'Paklan envió fotos y videos del producto para el visto bueno de la otra parte.';
      case 'receiver_rejected':
        return _isReceiver
            ? 'Rechazaste el producto. Paklan revisará tu caso y te contactará.'
            : 'La otra parte rechazó el producto. Paklan revisará el caso y te contactará.';
      case 'approved':
        return 'Visto bueno recibido. Paklan liberará el trato y enviará el producto a su destino.';
      case 'shipped_to_receiver':
        return _isReceiver
            ? 'Paklan envió tu producto a tu dirección. Sigue el paquete en el rastreo; se marcará como entregado automáticamente.'
            : 'Paklan envió el producto a su destino.';
      case 'delivered':
        return 'El producto fue entregado.';
    }
    return _s.stageLabel;
  }

  Widget _tracking(String title, String carrier, String tracking) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('$title: $carrier · $tracking', style: const TextStyle(fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    final progress = ((_stageOrder.indexOf(_s.stage == 'receiver_rejected' ? 'awaiting_receiver_approval' : _s.stage) + 1) /
            _stageOrder.length)
        .clamp(0.0, 1.0);
    final title = widget.showTitle
        ? (_isSender ? 'Tu producto hacia el Centro de verificación' : 'Producto de la otra parte')
        : 'Envío del producto';
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      color: AppColors.secondBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.local_shipping_outlined, color: AppColors.primaryButton),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(6)),
            const SizedBox(height: 6),
            Text(_s.stageLabel, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryButton)),
            const SizedBox(height: 6),
            Text(_message),
            if (_isSender && _s.guideUrl.isNotEmpty && _s.stage != 'awaiting_guide') ...[
              _tracking('Guía', _s.guideCarrier, _s.guideTracking),
              const SizedBox(height: 8),
              if (_s.stage == 'awaiting_shipment' || _s.stage == 'in_transit_to_center')
                OutlinedButton.icon(
                  onPressed: () => openExternal(context, _s.guideUrl),
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Descargar guía prepagada'),
                ),
            ],
            if (_isSender && _s.guideTracking.isNotEmpty && _s.stage != 'awaiting_guide')
              TrackingTimeline(
                kind: widget.kind,
                transactionId: widget.transactionId,
                shipment: _s.key,
                direction: 'inbound',
                title: 'Rastreo hacia el Centro de verificación',
              ),
            if (_isSender && _s.stage == 'awaiting_shipment') ...[
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryButton,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: _busy ? null : _markShipped,
                child: const Text('Ya envié mi producto', style: TextStyle(color: Colors.white)),
              ),
            ],
            if (_s.media.isNotEmpty && (_isReceiver || _isSender) && _s.stage != 'at_center') ...[
              const SizedBox(height: 12),
              const Text('Fotos y videos de la revisión', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              MediaGrid(media: _s.media),
              if (_s.mediaNote.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(_s.mediaNote, style: const TextStyle(fontStyle: FontStyle.italic)),
              ],
            ],
            if (_s.stage == 'receiver_rejected' && _s.rejectionReason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Motivo: ${_s.rejectionReason}', style: const TextStyle(color: Colors.redAccent)),
            ],
            if (_isReceiver && _s.stage == 'awaiting_receiver_approval') ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                    onPressed: _busy ? null : _reject,
                    child: const Text('Rechazar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryButton),
                    onPressed: _busy ? null : _approve,
                    child: const Text('Dar visto bueno', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ]),
            ],
            if (_isReceiver && _s.outboundTracking.isNotEmpty)
              TrackingTimeline(
                kind: widget.kind,
                transactionId: widget.transactionId,
                shipment: _s.key,
                direction: 'outbound',
                title: 'Rastreo de tu paquete',
              )
            else if (_s.outboundTracking.isNotEmpty)
              _tracking('Envío a destino', _s.outboundCarrier, _s.outboundTracking),
          ],
        ),
      ),
    );
  }
}
