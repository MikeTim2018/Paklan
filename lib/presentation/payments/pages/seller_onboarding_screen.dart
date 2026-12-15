import 'package:flutter/material.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';
import 'package:url_launcher/url_launcher.dart';

class SellerOnboardingScreen extends StatefulWidget {
  const SellerOnboardingScreen({super.key});

  @override
  State<SellerOnboardingScreen> createState() => _SellerOnboardingScreenState();
}

class _SellerOnboardingScreenState extends State<SellerOnboardingScreen> with WidgetsBindingObserver {
  static const _redirectBase = 'https://us-central1-paklan-45c3c.cloudfunctions.net/stripe_onboarding_redirect';
  static const _returnUrl = '$_redirectBase?result=return';
  static const _refreshUrl = '$_redirectBase?result=refresh';

  final StripeService _stripeService = StripeService();
  bool _loading = false;
  Map<String, dynamic>? _accountStatus;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAccountStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_loading) _checkAccountStatus();
  }

  Future<void> _checkAccountStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final status = await _stripeService.getAccountStatus();
      setState(() {
        _accountStatus = status;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _createAccount() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Create connected account
      final accountId = await _stripeService.createConnectedAccount(
        email: '', // Will use Firebase Auth email
        country: 'MX',
        accountType: 'express',
      );

      // Get onboarding link
      final onboardingUrl = await _stripeService.getAccountOnboardingLink(
        accountId: accountId,
        returnUrl: _returnUrl,
        refreshUrl: _refreshUrl,
      );

      // Launch onboarding URL
      final uri = Uri.parse(onboardingUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }

      // Refresh status
      await _checkAccountStatus();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _continueOnboarding() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final accountId = _accountStatus?['accountId'];
      if (accountId == null) {
        throw Exception('No account ID found');
      }

      final onboardingUrl = await _stripeService.getAccountOnboardingLink(
        accountId: accountId,
        returnUrl: _returnUrl,
        refreshUrl: _refreshUrl,
      );

      final uri = Uri.parse(onboardingUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }

      await _checkAccountStatus();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alta de cuenta de vendedor'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
            const SizedBox(height: 16),
            Text('Error: $_error'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _checkAccountStatus,
              child: const Text('Re-intentar', style: TextStyle(color: Colors.white),),
            ),
          ],
        ),
      );
    }

    if (_accountStatus == null || _accountStatus!['hasAccount'] != true) {
      return _buildNoAccountView();
    }

    if (_accountStatus!['detailsSubmitted'] == true &&
        _accountStatus!['chargesEnabled'] == true &&
        _accountStatus!['payoutsEnabled'] == true) {
      return _buildAccountCompleteView();
    }

    return _buildAccountIncompleteView();
  }

  Widget _buildNoAccountView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.store, size: 80, color: Theme.of(context).primaryColor),
            const SizedBox(height: 24),
            const Text(
              'Empieza a vender',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Completa tu perfil de vendedor para empezar a recibir pagos. Cargamos el 7% en todas las transacciones.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _createAccount,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              ),
              child: const Text('Empieza ahora', style: TextStyle(color: Colors.white),)
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountIncompleteView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.hourglass_empty, size: 80, color: Colors.orange[400]),
            const SizedBox(height: 24),
            const Text(
              'Alta en proceso',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              _accountStatus!['detailsSubmitted'] == true
                  ? 'Stripe está verificando tu información y cuenta bancaria. Esto puede tardar unos minutos; toca "Refrescar estatus". Si sigue igual, usa "Continuar el alta" para revisar que agregaste tu cuenta bancaria.'
                  : 'Necesitas completar tu perfil de vendedor antes de recibir pagos',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _continueOnboarding,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              ),
              child: const Text('Continuar el alta', style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _checkAccountStatus,
              child: const Text('Refrescar estatus'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountCompleteView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 80, color: Colors.green[400]),
            const SizedBox(height: 24),
            const Text(
              '¡Listo para vender!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tu cuenta de vendedor ya está completada. Ahora ya puedes recibir pagos de compradores.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildStatusRow(
                      'Cargos habilitados',
                      _accountStatus!['chargesEnabled'] == true,
                    ),
                    const Divider(),
                    _buildStatusRow(
                      'Pagos habilitados',
                      _accountStatus!['payoutsEnabled'] == true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(String label, bool enabled) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 16)),
        Icon(
          enabled ? Icons.check_circle : Icons.cancel,
          color: enabled ? Colors.green : Colors.red,
        ),
      ],
    );
  }
}
