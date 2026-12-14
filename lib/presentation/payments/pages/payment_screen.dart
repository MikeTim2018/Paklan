import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:paklan/presentation/payments/pages/stripe_service.dart';

class PaymentScreen extends StatefulWidget {
  final String sellerId;
  final int amount; // Amount in cents
  final String sellerName;
  final String? description;

  const PaymentScreen({
    super.key,
    required this.sellerId,
    required this.amount,
    required this.sellerName,
    this.description,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final StripeService _stripeService = StripeService();
  bool _processing = false;
  String? _error;

  int get _platformFee => (widget.amount * 0.07).round();
  int get _sellerAmount => widget.amount - _platformFee;

  String _formatAmount(int cents) {
    return NumberFormat.currency(symbol: '\$').format(cents / 100);
  }

  Future<void> _processPayment() async {
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final transactionId = await _stripeService.processPayment(
        amount: widget.amount,
        sellerId: widget.sellerId,
        merchantDisplayName: widget.sellerName,
        description: widget.description,
      );

      if (mounted) {
        // Payment successful
        Navigator.pop(context, transactionId);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment successful!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _processing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Payment'),
      ),
      body: _processing
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Processing payment...'),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Seller Info
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Paying',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.sellerName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (widget.description != null) ...[
                            const SizedBox(height: 8),
                            Text(widget.description!),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Amount Breakdown
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          _buildAmountRow(
                            'Subtotal',
                            _formatAmount(widget.amount),
                            isLarge: false,
                          ),
                          const Divider(height: 24),
                          _buildAmountRow(
                            'Platform Fee (7%)',
                            _formatAmount(_platformFee),
                            isLarge: false,
                            color: Colors.grey,
                          ),
                          const Divider(height: 24),
                          _buildAmountRow(
                            'Seller Receives',
                            _formatAmount(_sellerAmount),
                            isLarge: false,
                            color: Colors.green,
                          ),
                          const Divider(height: 24),
                          _buildAmountRow(
                            'Total',
                            _formatAmount(widget.amount),
                            isLarge: true,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Info Card
                  Card(
                    color: Colors.blue[50],
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue[700]),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Secure payment powered by Stripe. A 7% platform fee is included in this transaction.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.blue[900],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Error Message
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red[200]!),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red[700]),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _error!,
                              style: TextStyle(color: Colors.red[900]),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (_error != null) const SizedBox(height: 16),

                  // Pay Button
                  ElevatedButton(
                    onPressed: _processing ? null : _processPayment,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Theme.of(context).primaryColor,
                    ),
                    child: Text(
                      'Pay ${_formatAmount(widget.amount)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Powered by Stripe
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Secured by Stripe',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildAmountRow(
    String label,
    String amount, {
    required bool isLarge,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isLarge ? 18 : 16,
            fontWeight: isLarge ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            fontSize: isLarge ? 20 : 16,
            fontWeight: isLarge ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
        ),
      ],
    );
  }
}
