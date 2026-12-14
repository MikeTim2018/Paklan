import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/admin/source/admin_service.dart';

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

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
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
        title: const Text('Liberar pago'),
        content: Text(
            'Se transferirá \$${widget.item.amount} mxn a ${widget.item.sellerName}. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Liberar')),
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
      await _service.releaseDeal(widget.item.transactionId, comment);
      widget.onReleased();
      messenger.showSnackBar(const SnackBar(
        content: Text('Trato marcado como "Liberar"'),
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
    final item = widget.item;
    return Scaffold(
      appBar: BasicAppbar(height: 80, title: Text(item.name)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _row('Vendedor', item.sellerName),
            _row('Comprador', item.buyerName),
            _row('Monto', '\$${item.amount} mxn'),
            _row('Comisión', '\$${item.fee} mxn'),
            _row('Estado', item.isReleased ? 'Liberado' : 'Pendiente de verificación'),
            _row('ID', item.transactionId),
            if (item.dealDetails.isNotEmpty) _row('Detalles', item.dealDetails),
            const SizedBox(height: 20),
            if (item.isReleased)
              const Text('Este trato ya fue marcado como "Liberar".', textAlign: TextAlign.center)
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
              ElevatedButton(
                onPressed: _loading ? null : _release,
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: _loading
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Liberar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
