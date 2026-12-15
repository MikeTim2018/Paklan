import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:paklan/common/widgets/appbar/app_bar.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Buyer side: shows the release QR for a paid in-person deal.
class BuyerReleaseQr extends StatefulWidget {
  final String transactionId;
  const BuyerReleaseQr({super.key, required this.transactionId});

  @override
  State<BuyerReleaseQr> createState() => _BuyerReleaseQrState();
}

class _BuyerReleaseQrState extends State<BuyerReleaseQr> {
  late final Future<String> _payload = StripeService().getDealQr(widget.transactionId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _payload,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(),
          );
        }
        if (snap.hasError) {
          return Text(
            snap.error.toString(),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          );
        }
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.black12),
          ),
          child: QrImageView(data: snap.data!, size: 220),
        );
      },
    );
  }
}

/// Seller side: scans the buyer's QR and redeems it to release the funds.
class ScanReleaseQrPage extends StatefulWidget {
  const ScanReleaseQrPage({super.key});

  @override
  State<ScanReleaseQrPage> createState() => _ScanReleaseQrPageState();
}

class _ScanReleaseQrPageState extends State<ScanReleaseQrPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _processing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
    if (value == null) return;
    setState(() => _processing = true);
    await _controller.stop();
    try {
      await StripeService().redeemDealQr(value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entrega confirmada. Estamos liberando tu pago.')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      setState(() => _processing = false);
      await _controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(title: Text('Escanear QR')),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          if (_processing) const Center(child: CircularProgressIndicator()),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 40,
            child: Text(
              'Escanea el código QR que te muestra el comprador',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16, backgroundColor: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }
}
