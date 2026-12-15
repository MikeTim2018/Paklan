import 'package:flutter/material.dart';
import 'package:paklan/presentation/payments/pages/seller_onboarding_screen.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';

class _AccountsData {
  final Map<String, dynamic> account;
  final List<Map<String, dynamic>> cards;
  _AccountsData(this.account, this.cards);
}

class StripeAccountsTab extends StatefulWidget {
  const StripeAccountsTab({super.key});

  @override
  State<StripeAccountsTab> createState() => _StripeAccountsTabState();
}

class _StripeAccountsTabState extends State<StripeAccountsTab> {
  final _service = StripeService();
  late Future<_AccountsData> _future = _load();

  Future<_AccountsData> _load() async {
    final results = await Future.wait([
      _service.getAccountStatus().catchError((_) => <String, dynamic>{'hasAccount': false}),
      _service.getPaymentMethods().catchError((_) => <Map<String, dynamic>>[]),
    ]);
    return _AccountsData(
      results[0] as Map<String, dynamic>,
      results[1] as List<Map<String, dynamic>>,
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _openOnboarding() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SellerOnboardingScreen()),
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AccountsData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        final hasAccount = data.account['hasAccount'] == true;
        final children = <Widget>[];

        if (hasAccount) {
          children.add(_accountCard(data.account));
        }
        if (data.cards.isNotEmpty) {
          children.add(const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text('Tarjetas guardadas', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ));
          children.addAll(data.cards.map(_cardTile));
        }
        if (children.isEmpty) {
          children.add(_emptyState());
        }

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: children,
          ),
        );
      },
    );
  }

  Widget _accountCard(Map<String, dynamic> account) {
    final charges = account['chargesEnabled'] == true;
    final payouts = account['payoutsEnabled'] == true;
    final ready = account['detailsSubmitted'] == true && charges && payouts;
    final id = (account['accountId'] ?? '').toString();
    final shortId = id.length > 8 ? '…${id.substring(id.length - 6)}' : id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ready ? Icons.verified : Icons.pending_outlined,
                    color: ready ? Colors.green : Colors.orange),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Cuenta de cobro (Stripe)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            if (shortId.isNotEmpty) Text('Cuenta $shortId', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                _chip('Cobros', charges),
                _chip('Pagos a tu cuenta', payouts),
              ],
            ),
            if (!ready) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _openOnboarding,
                child: const Text('Completar configuración', style: TextStyle(color: Colors.white),),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool ok) => Chip(
        avatar: Icon(ok ? Icons.check_circle : Icons.cancel, size: 18, color: ok ? Colors.green : Colors.red),
        label: Text(label),
      );

  Widget _cardTile(Map<String, dynamic> pm) {
    final card = (pm['card'] as Map?) ?? const {};
    final brand = (card['brand'] ?? 'tarjeta').toString().toUpperCase();
    final last4 = card['last4'] ?? '••••';
    final month = card['expMonth']?.toString().padLeft(2, '0') ?? '--';
    final year = card['expYear']?.toString() ?? '--';
    return Card(
      child: ListTile(
        leading: const Icon(Icons.credit_card),
        title: Text('$brand •••• $last4'),
        subtitle: Text('Vence $month/$year'),
        trailing: pm['isDefault'] == true ? const Chip(label: Text('Predeterminada')) : null,
      ),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          const Icon(Icons.account_balance_outlined, size: 56, color: Colors.black38),
          const SizedBox(height: 12),
          const Text('No tienes cuentas de Stripe registradas',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _openOnboarding,
            child: const Text('Configurar cuenta de cobro', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
