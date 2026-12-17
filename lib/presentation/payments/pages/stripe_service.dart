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
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  // ============================================================================
  // CONNECTED ACCOUNTS (SELLER ONBOARDING)
  // ============================================================================

  /// Create a Stripe Connected Account for the current user (seller)
  Future<String> createConnectedAccount() async {
    try {
      final result = await _functions.httpsCallable('create_connected_account').call();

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
  Future<String> getAccountOnboardingLink({required String accountId}) async {
    try {
      final result = await _functions.httpsCallable('create_account_link').call({'accountId': accountId});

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

  /// Pays a deal: the server computes the amount from the deal itself, the
  /// buyer pays through the PaymentSheet and the server verifies the result.
  Future<void> payDeal(String transactionId, {String? addressId}) =>
      _payWithSheet('create_deal_payment_intent', 'confirm_deal_payment', transactionId, addressId: addressId);

  /// Pays the current user's share of a trade (shipping + Paklan fee, plus the
  /// money offered when the user is the one adding money).
  Future<void> payTrade(String transactionId, {String? addressId}) =>
      _payWithSheet('create_trade_payment_intent', 'confirm_trade_payment', transactionId, addressId: addressId);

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

  Future<void> _payWithSheet(String createFn, String confirmFn, String transactionId, {String? addressId}) async {
    final Map<String, dynamic> intent;
    try {
      final result = await _functions.httpsCallable(createFn).call({
        'transactionId': transactionId,
        if (addressId != null) 'addressId': addressId,
      });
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

  // ============================================================================
  // PAYMENT METHODS
  // ============================================================================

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


}
