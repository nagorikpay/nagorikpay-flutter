/// NagorikPay payment gateway client for Flutter.
///
/// Accept bKash, Nagad, Rocket, Upay and bank payments through NagorikPay.
///
/// **Security:** your NagorikPay brand API key is a server-side secret.
/// The recommended integration is to create and verify payments through
/// your own backend and only open the returned `payment_url` in the app
/// with [NagorikPayCheckoutPage]. Direct mode (passing [NagorikPayClient.apiKey]
/// in the app) is provided for testing / trusted internal apps only —
/// anyone can extract a key shipped inside an app binary.
library nagorikpay;

import 'dart:convert';

import 'package:http/http.dart' as http;

export 'src/checkout_page.dart';

/// Result of a payment creation request.
class NagorikPayPayment {
  const NagorikPayPayment({required this.paymentUrl, this.message});

  /// Checkout URL to open in a WebView / browser.
  final String paymentUrl;
  final String? message;
}

/// Verified transaction details returned by the NagorikPay API.
class NagorikPayTransaction {
  const NagorikPayTransaction({
    required this.transactionId,
    required this.status,
    required this.amount,
    this.fee,
    this.total,
    this.currency,
    this.paymentMethod,
    this.methodTransactionId,
    this.metadata,
    this.raw = const {},
  });

  factory NagorikPayTransaction.fromJson(Map<String, dynamic> json) {
    return NagorikPayTransaction(
      transactionId: json['transaction_id']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      amount: double.tryParse(json['amount']?.toString() ?? '') ?? 0,
      fee: double.tryParse(json['fee']?.toString() ?? ''),
      total: double.tryParse(json['total']?.toString() ?? ''),
      currency: json['currency']?.toString(),
      paymentMethod: json['payment_method']?.toString(),
      methodTransactionId: json['method_transaction_id']?.toString(),
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : null,
      raw: json,
    );
  }

  final String transactionId;

  /// `pending`, `completed` or `cancelled`.
  final String status;

  /// Paid amount in BDT.
  final double amount;
  final double? fee;
  final double? total;
  final String? currency;
  final String? paymentMethod;
  final String? methodTransactionId;
  final Map<String, dynamic>? metadata;
  final Map<String, dynamic> raw;

  bool get isCompleted => status == 'completed';
}

class NagorikPayException implements Exception {
  const NagorikPayException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'NagorikPayException: $message';
}

/// Client for the NagorikPay API.
///
/// Prefer calling [createPayment] and [verifyTransaction] from your backend
/// (see the security note at the top of this library). If you use direct
/// mode, pass your brand API key as [apiKey].
class NagorikPayClient {
  NagorikPayClient({required this.apiKey, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  /// Brand API key. Server-side secret — see library docs.
  final String apiKey;
  final http.Client _http;

  static const String createUrl =
      'https://secure-pay.nagorikpay.com/api/payment/create';
  static const String verifyUrl =
      'https://api.nagorikpay.com/api/transaction/verify';

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'API-KEY': apiKey,
      };

  /// Create a payment and return the checkout URL.
  ///
  /// Put your order reference and expected amount in [metadata] so your
  /// backend can match the verified transaction to the order later.
  Future<NagorikPayPayment> createPayment({
    required String customerName,
    required String customerEmail,
    required double amount,
    required String successUrl,
    required String cancelUrl,
    String? webhookUrl,
    Map<String, dynamic>? metadata,
  }) async {
    final response = await _http
        .post(
          Uri.parse(createUrl),
          headers: _headers,
          body: jsonEncode({
            'cus_name': customerName,
            'cus_email': customerEmail,
            'amount': amount,
            'success_url': successUrl,
            'cancel_url': cancelUrl,
            if (webhookUrl != null) 'webhook_url': webhookUrl,
            if (metadata != null) 'metadata': metadata,
          }),
        )
        .timeout(const Duration(seconds: 30));

    final body = _decode(response);
    final paymentUrl = body['payment_url']?.toString();

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        paymentUrl == null ||
        paymentUrl.isEmpty) {
      throw NagorikPayException(
        body['message']?.toString() ?? 'Payment creation failed.',
        statusCode: response.statusCode,
      );
    }

    return NagorikPayPayment(
      paymentUrl: paymentUrl,
      message: body['message']?.toString(),
    );
  }

  /// Verify a transaction. Check [NagorikPayTransaction.isCompleted], the
  /// metadata order reference and the paid amount before delivering value —
  /// ideally on your backend.
  Future<NagorikPayTransaction> verifyTransaction(
      String transactionId) async {
    final response = await _http
        .post(
          Uri.parse(verifyUrl),
          headers: _headers,
          body: jsonEncode({'transaction_id': transactionId}),
        )
        .timeout(const Duration(seconds: 30));

    final body = _decode(response);

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        body['status'] != 'success' ||
        body['data'] is! Map) {
      throw NagorikPayException(
        body['message']?.toString() ?? 'Transaction verification failed.',
        statusCode: response.statusCode,
      );
    }

    return NagorikPayTransaction.fromJson(
        Map<String, dynamic>.from(body['data'] as Map));
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      return decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  void close() => _http.close();
}
