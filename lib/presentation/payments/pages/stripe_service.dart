import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

class StripePaymentException implements Exception {
  final String message;
  final bool cancelled;
  StripePaymentException(this.message, {this.cancelled = false});

  @override
  String toString() => message;
}

class StripeService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  // ============================================================================
  // CONNECTED ACCOUNTS (SELLER ONBOARDING)
  // ============================================================================

  /// Create a Stripe Connected Account for the current user (seller)
  Future<String> createConnectedAccount({
    required String email,
    String country = 'MX',
    String accountType = 'express',
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final idToken = await user.getIdToken();
      final callable = _functions.httpsCallable('create_connected_account');

      final result = await callable.call({
        'email': email,
        'country': country,
        'accountType': accountType,
      });

      if (result.data['success'] == true) {
        return result.data['accountId'] as String;
      } else {
        throw Exception(result.data['error'] ?? 'Failed to create account');
      }
    } catch (e) {
      throw Exception('Error creating connected account: $e');
    }
  }

  /// Get the onboarding link for a seller to complete Stripe setup
  Future<String> getAccountOnboardingLink({
    required String accountId,
    required String returnUrl,
    required String refreshUrl,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final callable = _functions.httpsCallable('create_account_link');

      final result = await callable.call({
        'accountId': accountId,
        'returnUrl': returnUrl,
        'refreshUrl': refreshUrl,
      });

      if (result.data['success'] == true) {
        return result.data['url'] as String;
      } else {
        throw Exception(result.data['error'] ?? 'Failed to create onboarding link');
      }
    } catch (e) {
      throw Exception('Error getting onboarding link: $e');
    }
  }

  /// Check the status of the seller's connected account
  Future<Map<String, dynamic>> getAccountStatus() async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final callable = _functions.httpsCallable('get_account_status');
      final result = await callable.call();

      return result.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Error getting account status: $e');
    }
  }

  // ============================================================================
  // PAYMENTS
  // ============================================================================

  /// Create a payment intent (for buyers)
  Future<Map<String, dynamic>> createPaymentIntent({
    required int amount,
    required String sellerId,
    String currency = 'mxn',
    String? description,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final callable = _functions.httpsCallable('create_payment_intent');

      final result = await callable.call({
        'amount': amount,
        'currency': currency,
        'sellerId': sellerId,
        'description': description,
        'metadata': metadata ?? {},
      });

      if (result.data['success'] == true) {
        return {
          'clientSecret': result.data['clientSecret'],
          'paymentIntentId': result.data['paymentIntentId'],
          'transactionId': result.data['transactionId'],
          'amount': result.data['amount'],
          'platformFee': result.data['platformFee'],
          'sellerAmount': result.data['sellerAmount'],
        };
      } else {
        throw Exception(result.data['error'] ?? 'Failed to create payment intent');
      }
    } catch (e) {
      throw Exception('Error creating payment intent: $e');
    }
  }

  /// Pays a deal: the server computes the amount from the deal itself, the
  /// buyer pays through the PaymentSheet and the server verifies the result.
  Future<void> payDeal(String transactionId) =>
      _payWithSheet('create_deal_payment_intent', 'confirm_deal_payment', transactionId);

  /// Pays the current user's share of a trade (shipping + Paklan fee, plus the
  /// money offered when the user is the one adding money).
  Future<void> payTrade(String transactionId) =>
      _payWithSheet('create_trade_payment_intent', 'confirm_trade_payment', transactionId);

  /// QR payload the buyer shows to the seller (paid in-person deals only).
  Future<String> getDealQr(String transactionId) async {
    try {
      final result = await _functions.httpsCallable('get_deal_qr').call({'transactionId': transactionId});
      return (result.data as Map)['payload'] as String;
    } on FirebaseFunctionsException catch (e) {
      throw StripePaymentException(e.message ?? 'No se pudo generar el código QR');
    }
  }

  /// Seller side: redeems the scanned QR, which releases the funds.
  Future<void> redeemDealQr(String payload) async {
    try {
      await _functions.httpsCallable('redeem_deal_qr').call({'payload': payload});
    } on FirebaseFunctionsException catch (e) {
      throw StripePaymentException(e.message ?? 'No se pudo validar el código QR');
    }
  }

  Future<void> _payWithSheet(String createFn, String confirmFn, String transactionId) async {
    final Map<String, dynamic> intent;
    try {
      final result = await _functions.httpsCallable(createFn).call({'transactionId': transactionId});
      intent = Map<String, dynamic>.from(result.data as Map);
      if (intent['alreadyPaid'] == true) return;
    } on FirebaseFunctionsException catch (e) {
      throw StripePaymentException(e.message ?? 'No se pudo iniciar el pago');
    }

    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: intent['clientSecret'] as String,
          merchantDisplayName: 'Paklan',
          style: ThemeMode.system,
          billingDetailsCollectionConfiguration: const BillingDetailsCollectionConfiguration(
            name: CollectionMode.automatic,
          ),
        ),
      );
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        throw StripePaymentException('Pago cancelado', cancelled: true);
      }
      throw StripePaymentException(e.error.localizedMessage ?? 'El pago falló');
    }

    try {
      final result = await _functions.httpsCallable(confirmFn).call({'transactionId': transactionId});
      if (result.data['paid'] != true) {
        throw StripePaymentException(
            'Tu pago sigue en proceso, te avisaremos cuando se confirme.');
      }
    } on FirebaseFunctionsException catch (e) {
      throw StripePaymentException(e.message ?? 'No se pudo confirmar el pago');
    }
  }

  /// Complete a payment using Stripe Payment Sheet
  Future<void> presentPaymentSheet({
    required String clientSecret,
    required String merchantDisplayName,
  }) async {
    try {
      // Initialize payment sheet
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: merchantDisplayName,
          style: ThemeMode.system,
          appearance: const PaymentSheetAppearance(
            colors: PaymentSheetAppearanceColors(
              primary: Color(0xFF6366F1),
            ),
          ),
        ),
      );

      // Present payment sheet
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        throw Exception('Payment cancelled');
      }
      throw Exception('Payment failed: ${e.error.message}');
    } catch (e) {
      throw Exception('Payment error: $e');
    }
  }

  /// Process a payment from start to finish
  Future<String> processPayment({
    required int amount,
    required String sellerId,
    required String merchantDisplayName,
    String currency = 'mxn',
    String? description,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      // Create payment intent
      final paymentData = await createPaymentIntent(
        amount: amount,
        sellerId: sellerId,
        currency: currency,
        description: description,
        metadata: metadata,
      );

      // Present payment sheet
      await presentPaymentSheet(
        clientSecret: paymentData['clientSecret'],
        merchantDisplayName: merchantDisplayName,
      );

      // Return transaction ID
      return paymentData['transactionId'] as String;
    } catch (e) {
      throw Exception('Error processing payment: $e');
    }
  }

  // ============================================================================
  // PAYMENT METHODS
  // ============================================================================

  /// Attach a payment method to the current user
  Future<void> attachPaymentMethod(String paymentMethodId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final callable = _functions.httpsCallable('attach_payment_method');

      final result = await callable.call({
        'paymentMethodId': paymentMethodId,
      });

      if (result.data['success'] != true) {
        throw Exception(result.data['error'] ?? 'Failed to attach payment method');
      }
    } catch (e) {
      throw Exception('Error attaching payment method: $e');
    }
  }

  /// Get user's saved payment methods
  Future<List<Map<String, dynamic>>> getPaymentMethods() async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final callable = _functions.httpsCallable('get_payment_methods');
      final result = await callable.call();

      return List<Map<String, dynamic>>.from(
        result.data['paymentMethods'] ?? []
      );
    } catch (e) {
      throw Exception('Error getting payment methods: $e');
    }
  }

  // ============================================================================
  // TRANSACTIONS
  // ============================================================================

  /// Get user's transactions (buyer or seller)
  Stream<List<PaymentTransaction>> getUserTransactions() {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');

    return _firestore
        .collection('paymentTransactions')
        .where('buyerId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return PaymentTransaction.fromFirestore(doc);
      }).toList();
    });
  }

  /// Get seller's transactions
  Stream<List<PaymentTransaction>> getSellerTransactions() {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');

    return _firestore
        .collection('paymentTransactions')
        .where('sellerId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return PaymentTransaction.fromFirestore(doc);
      }).toList();
    });
  }

  /// Get transaction by ID
  Future<PaymentTransaction?> getTransaction(String transactionId) async {
    try {
      final doc = await _firestore
          .collection('paymentTransactions')
          .doc(transactionId)
          .get();

      if (!doc.exists) return null;
      return PaymentTransaction.fromFirestore(doc);
    } catch (e) {
      throw Exception('Error getting transaction: $e');
    }
  }
}

// ============================================================================
// MODELS
// ============================================================================

class PaymentTransaction {
  final String id;
  final String buyerId;
  final String sellerId;
  final String sellerStripeAccountId;
  final int amount;
  final int platformFee;
  final int sellerAmount;
  final String currency;
  final String status;
  final String? paymentIntentId;
  final String? transferId;
  final String? description;
  final Map<String, dynamic>? metadata;
  final DateTime createdAt;
  final DateTime updatedAt;

  PaymentTransaction({
    required this.id,
    required this.buyerId,
    required this.sellerId,
    required this.sellerStripeAccountId,
    required this.amount,
    required this.platformFee,
    required this.sellerAmount,
    required this.currency,
    required this.status,
    this.paymentIntentId,
    this.transferId,
    this.description,
    this.metadata,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PaymentTransaction.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PaymentTransaction(
      id: doc.id,
      buyerId: data['buyerId'] ?? '',
      sellerId: data['sellerId'] ?? '',
      sellerStripeAccountId: data['sellerStripeAccountId'] ?? '',
      amount: data['amount'] ?? 0,
      platformFee: data['platformFee'] ?? 0,
      sellerAmount: data['sellerAmount'] ?? 0,
      currency: data['currency'] ?? 'usd',
      status: data['status'] ?? 'pending',
      paymentIntentId: data['paymentIntentId'],
      transferId: data['transferId'],
      description: data['description'],
      metadata: data['metadata'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  String get formattedAmount {
    return '\$${(amount / 100).toStringAsFixed(2)}';
  }

  String get formattedPlatformFee {
    return '\$${(platformFee / 100).toStringAsFixed(2)}';
  }

  String get formattedSellerAmount {
    return '\$${(sellerAmount / 100).toStringAsFixed(2)}';
  }
}
