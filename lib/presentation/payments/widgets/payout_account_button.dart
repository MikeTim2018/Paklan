import 'package:flutter/material.dart';
import 'package:paklan/presentation/payments/pages/seller_onboarding_screen.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';

/// "Configurar cuenta de cobro" button that disappears once the seller's Stripe
/// account is fully set up. While the status loads nothing is shown.
class PayoutAccountButton extends StatefulWidget {
  /// Optional hint shown above the button, only while the account is not ready.
  final String? hint;
  const PayoutAccountButton({super.key, this.hint});

  @override
  State<PayoutAccountButton> createState() => _PayoutAccountButtonState();
}

class _PayoutAccountButtonState extends State<PayoutAccountButton> {
  late Future<bool> _ready = _load();

  Future<bool> _load() async {
    try {
      final status = await StripeService().getAccountStatus();
      return status['hasAccount'] == true &&
          status['detailsSubmitted'] == true &&
          status['chargesEnabled'] == true &&
          status['payoutsEnabled'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SellerOnboardingScreen()),
    );
    if (mounted) setState(() => _ready = _load());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done || snapshot.data == true) {
          return const SizedBox.shrink();
        }
        return Column(
          children: [
            if (widget.hint != null) ...[
              Text(
                widget.hint!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.black54),
              ),
              const SizedBox(height: 10),
            ],
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(200, 50)),
              onPressed: _open,
              child: const Text('Configurar cuenta de cobro', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}
