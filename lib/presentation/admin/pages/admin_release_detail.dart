import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/core/configs/theme/app_colors.dart';
import 'package:paklan/data/admin/source/admin_service.dart';
import 'package:paklan/data/fulfillment/fulfillment_service.dart';
import 'package:paklan/presentation/admin/widgets/admin_shipment_panel.dart';

class AdminReleaseDetail extends StatefulWidget {
  final PendingRelease item;
  final VoidCallback onReleased;
  const AdminReleaseDetail({super.key, required this.item, required this.onReleased});

  @override
  State<AdminReleaseDetail> createState() => _AdminReleaseDetailState();
}

class _AdminReleaseDetailState extends State<AdminReleaseDetail> {
  final AdminService _service = AdminService();
  final TextEditingController _comment = TextEditingController();
  bool _loading = false;
  String? _error;
  late PendingRelease _item = widget.item;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  bool get _tradeHasMoney => _item.isTrade && (double.tryParse(_item.amount) ?? 0) > 0;

  // Reloads the item after a shipment action; closes the page when it left the queue.
  Future<void> _reload() async {
    widget.onReleased();
    try {
      final items = await _service.pendingReleases();
      final match = items.where((i) => i.transactionId == _item.transactionId && i.kind == _item.kind);
      if (!mounted) return;
      if (match.isEmpty) {
        Navigator.pop(context);
      } else {
        setState(() => _item = match.first);
      }
    } on AdminException {
      // Keep the current data; the next action will refresh it.
    }
  }

  Future<void> _cancel() async {
    final comment = _comment.text.trim();
    if (comment.length < 3) {
      setState(() => _error = 'Agrega un comentario con el motivo de la cancelación.');
      return;
    }
    var fullRefund = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Cancelar y reembolsar'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('El trato se cancelará y se reembolsará a los compradores. Esta acción no se puede deshacer.'),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Reembolsar también la comisión de Paklan'),
                value: fullRefund,
                onChanged: (v) => setDialogState(() => fullRefund = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Volver')),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Cancelar trato')),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await FulfillmentService().cancelTransaction(
        _item.kind,
        _item.transactionId,
        comment,
        fullRefund: fullRefund,
      );
      widget.onReleased();
      messenger.showSnackBar(const SnackBar(
        content: Text('Trato cancelado y reembolso en proceso'),
        behavior: SnackBarBehavior.floating,
      ));
      navigator.pop();
    } on FulfillmentException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Ocurrió un error inesperado.';
      });
    }
  }

  List<Widget> _shipmentPanels() {
    final item = _item;
    final keys = item.shipments.keys.toList()..sort();
    return [
      for (final key in keys)
        AdminShipmentPanel(
          key: ValueKey('${item.transactionId}-$key'),
          kind: item.kind,
          transactionId: item.transactionId,
          shipment: item.shipments[key]!,
          title: item.isTrade
              ? (key == 'traderA' ? 'Producto de ${item.sellerName}' : 'Producto de ${item.buyerName}')
              : 'Producto del trato',
          senderName: key == 'traderB' ? item.buyerName : item.sellerName,
          receiverName: key == 'traderA' ? item.buyerName : (item.isTrade ? item.sellerName : item.buyerName),
          receiverAddress: item.addresses[item.isTrade ? (key == 'traderA' ? 'traderB' : 'traderA') : 'deal'],
          parentReleased: item.parentReleased,
          onChanged: _reload,
        ),
    ];
  }

  Future<void> _release() async {
    final comment = _comment.text.trim();
    if (comment.length < 3) {
      setState(() => _error = 'Agrega un comentario de la verificación.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_item.isTrade ? 'Completar trueque' : 'Liberar pago'),
        content: Text(_item.isTrade
            ? (_tradeHasMoney
                ? 'Se transferirán \$${_item.amount} mxn a ${_item.sellerName} y el trueque se completará. Esta acción no se puede deshacer.'
                : 'El trueque se marcará como completado para ambas partes. Esta acción no se puede deshacer.')
            : 'Se transferirá \$${_item.amount} mxn a ${_item.sellerName}. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(_item.isTrade ? 'Completar' : 'Liberar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      if (_item.isTrade) {
        await _service.completeTrade(_item.transactionId, comment);
      } else {
        await _service.releaseDeal(_item.transactionId, comment);
      }
      widget.onReleased();
      messenger.showSnackBar(SnackBar(
        content: Text(_item.isTrade ? (_tradeHasMoney ? 'Trueque verificado, liberando dinero' : 'Trueque marcado como "Completado"') : 'Trato marcado como "Liberar"'),
        behavior: SnackBarBehavior.floating,
      ));
      navigator.pop();
    } on AdminException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Ocurrió un error inesperado.';
      });
    }
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.black54))),
            Expanded(child: Text(value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Al liberar, aceptas los términos y condiciones de Paklan.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ),
      ),
      appBar: BasicAppbar(height: 80, title: Text(item.name)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _row('Tipo', item.isTrade ? 'Trueque' : 'Compra / venta'),
            _row(item.isTrade ? 'Participante A' : 'Vendedor', item.sellerName),
            _row(item.isTrade ? 'Participante B' : 'Comprador', item.buyerName),
            if (!item.isTrade) ...[
              _row('Monto', '\$${item.amount} mxn'),
              _row('Comisión', '\$${item.fee} mxn'),
            ] else if (_tradeHasMoney)
              _row('Dinero a transferir', '\$${item.amount} mxn'),
            _row('Estado', item.parentReleased ? 'Liberado' : 'Pendiente de verificación'),
            if (item.hasFulfillment) ...[
              const SizedBox(height: 12),
              const Text('Centro de verificación Paklan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ..._shipmentPanels(),
            ],
            _row('ID', item.transactionId),
            if (item.dealDetails.isNotEmpty) _row('Detalles', item.dealDetails),
            const SizedBox(height: 20),
            if (item.parentReleased)
              const Text('Este trato ya fue liberado.', textAlign: TextAlign.center)
            else ...[
              TextField(
                controller: _comment,
                maxLines: 4,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Comentario de verificación',
                  hintText: 'Productos recibidos y verificados...',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ),
              if (item.hasFulfillment && !item.allShipmentsApproved)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Para liberar, cada envío debe estar revisado y con el visto bueno de quien recibe.',
                    style: TextStyle(color: Colors.black54),
                  ),
                ),
              ElevatedButton(
                onPressed: _loading || (item.hasFulfillment && !item.allShipmentsApproved) ? null : _release,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryButton,
                  minimumSize: const Size.fromHeight(52),
                ),
                child: _loading
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(item.isTrade ? 'Verificado / Completar' : 'Liberar', style: const TextStyle(color: Colors.white)),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loading ? null : _cancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Cancelar y reembolsar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
