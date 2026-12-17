import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/fulfillment/fulfillment_service.dart';
import 'package:paklan/presentation/fulfillment/shipments_section.dart';
import 'package:paklan/presentation/fulfillment/tracking_timeline.dart';

/// Administración controls for one shipment through the Centro de verificación Paklan.
class AdminShipmentPanel extends StatefulWidget {
  final String kind;
  final String transactionId;
  final Shipment shipment;
  final String title;
  final String senderName;
  final String receiverName;
  final Map<String, dynamic>? receiverAddress;
  final bool parentReleased; // the deal/trade is in "Liberar" or "Completado"
  final Future<void> Function() onChanged;

  const AdminShipmentPanel({
    super.key,
    required this.kind,
    required this.transactionId,
    required this.shipment,
    required this.title,
    required this.senderName,
    required this.receiverName,
    required this.receiverAddress,
    required this.parentReleased,
    required this.onChanged,
  });

  @override
  State<AdminShipmentPanel> createState() => _AdminShipmentPanelState();
}

const _carriers = ['Estafeta', 'Redpack', 'DHL', 'FedEx', 'UPS', 'Paquetexpress'];

class _AdminShipmentPanelState extends State<AdminShipmentPanel> {
  final FulfillmentService _service = FulfillmentService();
  final TextEditingController _carrier = TextEditingController();
  final TextEditingController _tracking = TextEditingController();
  final TextEditingController _note = TextEditingController();
  PlatformFile? _label;
  PlatformFile? _outboundPhoto;
  List<PlatformFile> _media = [];
  bool _busy = false;
  String? _error;

  Shipment get _s => widget.shipment;

  @override
  void dispose() {
    _carrier.dispose();
    _tracking.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      _carrier.clear();
      _tracking.clear();
      _note.clear();
      _label = null;
      _outboundPhoto = null;
      _media = [];
      await widget.onChanged();
    } on FulfillmentException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Ocurrió un error inesperado.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickLabel() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg']);
    if (file != null) setState(() => _label = file);
  }

  Future<void> _pickOutboundPhoto() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['png', 'jpg', 'jpeg']);
    if (file != null) setState(() => _outboundPhoto = file);
  }

  Future<void> _pickMedia() async {
    final files = await FilePicker.pickFiles(type: FileType.media);
    if (files.isNotEmpty) setState(() => _media = files.take(12).toList());
  }

  bool _isVideo(PlatformFile file) {
    final ext = (file.extension ?? '').toLowerCase();
    return const ['mp4', 'mov', 'm4v', 'avi', 'webm', '3gp', 'mkv'].contains(ext);
  }

  Future<void> _attachGuide() => _run(() async {
        final label = _label;
        if (_carrier.text.trim().isEmpty || _tracking.text.trim().isEmpty || label?.path == null) {
          throw FulfillmentException('Captura la paquetería, el número de guía y selecciona el archivo de la guía.');
        }
        final uploaded = await _service.upload(
          folder: 'guides',
          kind: widget.kind,
          transactionId: widget.transactionId,
          file: File(label!.path!),
          fileName: label.name,
        );
        await _service.attachGuide(
          widget.kind,
          widget.transactionId,
          _s.key,
          carrier: _carrier.text.trim(),
          trackingNumber: _tracking.text.trim(),
          labelUrl: uploaded.url,
          labelPath: uploaded.path,
        );
      });

  Future<void> _submitMedia() => _run(() async {
        if (_media.isEmpty) {
          throw FulfillmentException('Selecciona al menos una foto o video de la revisión.');
        }
        final uploaded = <Map<String, String>>[];
        for (final file in _media) {
          if (file.path == null) continue;
          final result = await _service.upload(
            folder: 'verification',
            kind: widget.kind,
            transactionId: widget.transactionId,
            file: File(file.path!),
            fileName: file.name,
          );
          uploaded.add({'url': result.url, 'path': result.path, 'type': _isVideo(file) ? 'video' : 'image'});
        }
        await _service.submitMedia(widget.kind, widget.transactionId, _s.key, media: uploaded, note: _note.text.trim());
      });

  Future<void> _shipOutbound() => _run(() async {
        if (_carrier.text.trim().isEmpty || _tracking.text.trim().isEmpty) {
          throw FulfillmentException('Captura la paquetería y el número de guía.');
        }
        final photo = _outboundPhoto;
        String? imageUrl;
        if (photo?.path != null) {
          final uploaded = await _service.upload(
            folder: 'outbound',
            kind: widget.kind,
            transactionId: widget.transactionId,
            file: File(photo!.path!),
            fileName: photo.name,
          );
          imageUrl = uploaded.url;
        }
        await _service.shipOutbound(
          widget.kind,
          widget.transactionId,
          _s.key,
          carrier: _carrier.text.trim(),
          trackingNumber: _tracking.text.trim(),
          imageUrl: imageUrl,
        );
      });

  Future<void> _markDeliveredManually() => _run(() async {
        await _service.markDelivered(widget.kind, widget.transactionId, _s.key, note: _note.text.trim());
      });

  Widget _carrierField() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(_carrier, 'Paquetería'),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, children: [
              for (final name in _carriers)
                ActionChip(
                  label: Text(name, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _carrier.text = name),
                ),
            ]),
          ),
        ],
      );

  Widget _timeline(String direction, String title) => TrackingTimeline(
        key: ValueKey('${_s.key}-$direction-${direction == 'inbound' ? _s.guideTracking : _s.outboundTracking}'),
        kind: widget.kind,
        transactionId: widget.transactionId,
        shipment: _s.key,
        direction: direction,
        title: title,
      );

  Widget _field(TextEditingController controller, String label) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
        ),
      );

  Widget _action(String text, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: ElevatedButton(
          onPressed: _busy ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryButton,
            minimumSize: const Size.fromHeight(46),
          ),
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(text, style: const TextStyle(color: Colors.white)),
        ),
      );

  Widget _addressBlock() {
    final a = widget.receiverAddress;
    if (a == null) {
      return const Text('Sin dirección de entrega registrada.', style: TextStyle(color: Colors.redAccent));
    }
    String v(String k) => (a[k] ?? '').toString();
    final intNumber = v('intNumber').isNotEmpty ? ', Int. ${v('intNumber')}' : '';
    return Text(
      '${v('recipientName')} · Tel. ${v('phone')}\n'
      '${v('street')} ${v('extNumber')}$intNumber\n'
      '${v('colonia')}, C.P. ${v('postalCode')}, ${v('city')}, ${v('state')}'
      '${v('references').isNotEmpty ? '\nRef: ${v('references')}' : ''}',
    );
  }

  List<Widget> _stageControls() {
    switch (_s.stage) {
      case 'awaiting_guide':
      case 'awaiting_shipment':
        return [
          if (_s.stage == 'awaiting_shipment')
            Text('Guía actual: ${_s.guideCarrier} · ${_s.guideTracking}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          if (_s.stage == 'awaiting_shipment') _timeline('inbound', 'Rastreo del vendedor al Centro'),
          _carrierField(),
          _field(_tracking, 'Número de guía'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickLabel,
            icon: const Icon(Icons.attach_file),
            label: Text(_label?.name ?? 'Seleccionar archivo de la guía (PDF o imagen)'),
          ),
          _action(_s.stage == 'awaiting_guide' ? 'Enviar guía al vendedor' : 'Reemplazar guía', _attachGuide),
          if (_s.stage == 'awaiting_shipment')
            _action('Marcar recibido en el Centro',
                () => _run(() => _service.markReceived(widget.kind, widget.transactionId, _s.key))),
        ];
      case 'in_transit_to_center':
        return [
          const Text('El vendedor reportó el envío.'),
          _timeline('inbound', 'Rastreo del vendedor al Centro'),
          _action('Marcar recibido en el Centro',
              () => _run(() => _service.markReceived(widget.kind, widget.transactionId, _s.key))),
        ];
      case 'at_center':
      case 'receiver_rejected':
        return [
          if (_s.stage == 'receiver_rejected')
            Text('Rechazado: ${_s.rejectionReason}', style: const TextStyle(color: Colors.redAccent)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickMedia,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(_media.isEmpty ? 'Seleccionar fotos y videos' : '${_media.length} archivo(s) seleccionados'),
          ),
          _field(_note, 'Nota para quien recibe (opcional)'),
          _action('Enviar para visto bueno', _submitMedia),
        ];
      case 'awaiting_receiver_approval':
        return [
          MediaGrid(media: _s.media),
          const SizedBox(height: 6),
          Text('Esperando el visto bueno de ${widget.receiverName}.'),
        ];
      case 'approved':
        if (!widget.parentReleased) {
          return [const Text('Visto bueno recibido. Libera el trato para poder enviarlo al comprador.')];
        }
        return [
          const Text(
              'Visto bueno recibido. Captura la guía del envío al destinatario; el rastreo marcará la entrega automáticamente.'),
          _carrierField(),
          _field(_tracking, 'Número de guía'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickOutboundPhoto,
            icon: const Icon(Icons.image_outlined),
            label: Text(_outboundPhoto?.name ?? 'Foto de la guía o comprobante (opcional)'),
          ),
          _action('Marcar enviado al destinatario', _shipOutbound),
        ];
      case 'shipped_to_receiver':
        return [
          Text('Enviado: ${_s.outboundCarrier} · ${_s.outboundTracking}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          _timeline('outbound', 'Rastreo al comprador'),
          _manualDelivery(),
        ];
      default:
        return [const Text('Entregado.')];
    }
  }

  /// The carrier's tracking completes the delivery; the manual option appears while tracking is unavailable
  /// or the carrier has not reported any event.
  Widget _manualDelivery() {
    final id = ShipmentTracking.docId(widget.kind, widget.transactionId, _s.key, 'outbound');
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('shipmentTracking').doc(id).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const SizedBox.shrink();
        final data = snapshot.data?.data();
        final unavailable = data == null || data['unavailable'] == true;
        final noEvents = ((data?['checkpoints'] as List?) ?? const []).isEmpty;
        if (!unavailable && !noEvents) {
          return const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'La entrega se marcará sola cuando la paquetería la confirme.',
              style: TextStyle(color: Colors.black54, fontSize: 13),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(
              unavailable
                  ? 'Sin rastreo automático: confirma la entrega manualmente.'
                  : 'La paquetería aún no reporta eventos. Si ya confirmaste la entrega, márcala manualmente.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            _field(_note, 'Evidencia de entrega (acuse, llamada, etc.)'),
            _action('Confirmar entrega (recibido)', _markDeliveredManually),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: AppColors.secondBackground,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('${widget.senderName} → Centro → ${widget.receiverName}',
                style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 4),
            Text(_s.stageLabel, style: const TextStyle(color: AppColors.primaryButton, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text('Dirección de destino', style: TextStyle(fontWeight: FontWeight.w600)),
            _addressBlock(),
            ..._stageControls(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
      ),
    );
  }
}
