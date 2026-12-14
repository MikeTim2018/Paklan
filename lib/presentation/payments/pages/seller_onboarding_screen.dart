import 'package:flutter/material.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';
import 'package:url_launcher/url_launcher.dart';

class SellerOnboardingScreen extends StatefulWidget {
  const SellerOnboardingScreen({super.key});

  @override
  State<SellerOnboardingScreen> createState() => _SellerOnboardingScreenState();
}

class _SellerOnboardingScreenState extends State<SellerOnboardingScreen> {
  final StripeService _stripeService = StripeService();
  bool _loading = false;
  Map<String, dynamic>? _accountStatus;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkAccountStatus();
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
        returnUrl: 'myapp://stripe-return',
        refreshUrl: 'myapp://stripe-refresh',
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
        returnUrl: 'myapp://stripe-return',
        refreshUrl: 'myapp://stripe-refresh',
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
        title: const Text('Seller Setup'),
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
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_accountStatus == null || _accountStatus!['hasAccount'] != true) {
      return _buildNoAccountView();
    }

    if (_accountStatus!['detailsSubmitted'] == true &&
        _accountStatus!['chargesEnabled'] == true) {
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
              'Start Selling',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Complete your seller profile to start receiving payments. We charge a 7% platform fee on all transactions.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _createAccount,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              ),
              child: const Text('Get Started'),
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
              'Setup In Progress',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'You need to complete your seller profile before you can receive payments.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _continueOnboarding,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              ),
              child: const Text('Continue Setup'),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _checkAccountStatus,
              child: const Text('Refresh Status'),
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
              'Ready to Sell!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Your seller account is fully set up. You can now receive payments from buyers.',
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
                      'Charges Enabled',
                      _accountStatus!['chargesEnabled'] == true,
                    ),
                    const Divider(),
                    _buildStatusRow(
                      'Payouts Enabled',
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
