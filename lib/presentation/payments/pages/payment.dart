import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/data/addresses/address_service.dart';
import 'package:paklan/presentation/addresses/widgets/address_picker.dart';
import 'package:paklan/domain/transactions/entity/status.dart';
import 'package:paklan/domain/transactions/entity/transaction.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';

class Payment extends StatefulWidget {
  final TransactionEntity transaction;
  final StatusEntity status;
  const Payment({super.key, required this.transaction, required this.status});

  @override
  State<Payment> createState() => _PaymentState();
}

class _PaymentState extends State<Payment> {
  final StripeService _stripeService = StripeService();
  bool _processing = false;
  String? _error;
  UserAddress? _address;

  bool get _needsAddress => widget.transaction.typeOfDeal != 'En persona';

  double get _amount => double.tryParse(widget.transaction.amount ?? '') ?? 0;
  late double _fee = double.tryParse(widget.transaction.fee ?? '') ?? 0;
  late Map<String, dynamic>? _breakdown = widget.transaction.feeBreakdown;

  @override
  void initState() {
    super.initState();
    _refreshFee();
  }

  // The fee depends on the seller's tax document, so read the latest value.
  Future<void> _refreshFee() async {
    final id = widget.transaction.transactionId;
    if (id == null || id.isEmpty) return;
    try {
      final data = (await FirebaseFirestore.instance.collection('transactions').doc(id).get()).data();
      if (data == null || !mounted) return;
      setState(() {
        _fee = double.tryParse((data['fee'] ?? '').toString()) ?? _fee;
        _breakdown = data['feeBreakdown'] is Map ? Map<String, dynamic>.from(data['feeBreakdown']) : _breakdown;
      });
    } catch (_) {}
  }

  String _money(double value) => '\$${value.toStringAsFixed(2)} mxn';

  Future<void> _pay() async {
    setState(() {
      _processing = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await _stripeService.payDeal(
        widget.transaction.transactionId!,
        addressId: _needsAddress ? _address?.id : null,
      );
      messenger.showSnackBar(SnackBar(
        content: Text(_needsAddress
            ? '¡Pago realizado! Tu trato pasó a revisión en Paklan.'
            : '¡Pago realizado! Ya puedes mostrar tu código QR al vendedor.'),
        behavior: SnackBarBehavior.floating,
      ));
      navigator.pop();
    } on StripePaymentException catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = e.cancelled ? null : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = 'Ocurrió un error inesperado, intenta de nuevo.';
      });
    }
  }

  Widget _row(String label, String value, {bool bold = false}) {
    final style = TextStyle(fontSize: bold ? 18 : 15, fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(label, style: style), Text(value, style: style)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Icon(Icons.horizontal_rule, size: 45)),
      child: Scaffold(
        appBar: BasicAppbar(hideBack: true, title: const Text('Detalle del monto')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Al pagar, aceptas los términos y condiciones de Paklan.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.transaction.name ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('Vendedor: ${widget.transaction.sellerDisplayName ?? ''}',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 20),
              _row('Monto acordado', _money(_amount)),
              if (_breakdown != null) ...[
                if (((_breakdown!['shipping'] ?? 0) as num) > 0)
                  _row('Envío', _money(((_breakdown!['shipping']) as num).toDouble())),
                _row('IVA (${(((_breakdown!['ivaRate'] ?? 0.16) as num) * 100).toStringAsFixed(0)}%)',
                    _money(((_breakdown!['iva'] ?? 0) as num).toDouble())),
                _row('Comisión Paklan (10%)', _money(((_breakdown!['paklan'] ?? 0) as num).toDouble())),
              ] else
                _row('Comisión', _money(_fee)),
              const Divider(color: Colors.white38),
              _row('Total a pagar', _money(_amount + _fee), bold: true),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock_outline, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pago seguro con Stripe. Paklan recibe tu pago y lo mantiene seguro hasta que tu producto se valide para al final transferirle al vendedor.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              if (_needsAddress) ...[
                const SizedBox(height: 20),
                AddressPicker(onChanged: (address) => setState(() => _address = address)),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _processing || (_needsAddress && _address == null) ? null : _pay,
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: _processing
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Pagar ${_money(_amount + _fee)}', style: TextStyle(color: Colors.white),),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
