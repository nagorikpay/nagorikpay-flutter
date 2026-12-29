<p align="center"><img src="https://raw.githubusercontent.com/nagorikpay/nagorikpay/main/assets/logo.png" alt="NagorikPay" width="340" /></p>

# NagorikPay Flutter Package

Accept payments in your Flutter app through [NagorikPay](https://nagorikpay.com) (bKash, Nagad, Rocket, Upay and bank).

## ⚠️ Security first — read this

Your NagorikPay brand **API key is a server-side secret**. Anyone can extract a key shipped inside an app binary.

**Recommended integration:**

1. Your **backend** creates the payment with the API key and returns the `payment_url` to the app.
2. The app opens that URL with `NagorikPayCheckoutPage` from this package.
3. Your backend confirms the payment via webhook + server-to-server verification, checking the metadata order reference and paid amount, before delivering anything.

The `NagorikPayClient` in this package can call the API directly from the app (**direct mode**). Use that only for testing or trusted internal apps — never ship your real API key in a public app.

## Installation

```yaml
dependencies:
  nagorikpay: ^1.0.0
```

```bash
flutter pub get
```

Android: make sure your app has internet permission in `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

## Usage (recommended: backend creates the payment)

```dart
import 'package:flutter/material.dart';
import 'package:nagorikpay/nagorikpay.dart';

// 1. Ask YOUR backend to create the payment; it returns payment_url.
// 2. Open the checkout page:
final result = await Navigator.push<NagorikPayCheckoutResult>(
  context,
  MaterialPageRoute(
    builder: (_) => NagorikPayCheckoutPage(
      paymentUrl: paymentUrlFromYourBackend,
      successUrl: 'https://your-site.com/payment/success',
      cancelUrl: 'https://your-site.com/payment/cancel',
    ),
  ),
);

if (result == NagorikPayCheckoutResult.success) {
  // Customer finished checkout. Confirm with your backend before
  // showing the order as paid.
}
```

## Usage (direct mode — testing only)

```dart
import 'package:nagorikpay/nagorikpay.dart';

final client = NagorikPayClient(apiKey: 'your-brand-api-key');

final payment = await client.createPayment(
  customerName: 'Customer Name',
  customerEmail: 'customer@example.com',
  amount: 500, // BDT
  successUrl: 'https://your-site.com/payment/success',
  cancelUrl: 'https://your-site.com/payment/cancel',
  webhookUrl: 'https://your-site.com/nagorikpay/webhook',
  metadata: {'order_id': 123, 'amount_bdt': 500},
);

// Open payment.paymentUrl with NagorikPayCheckoutPage (above).

final transaction = await client.verifyTransaction('transaction-id');
if (transaction.isCompleted) {
  // Also check transaction.metadata order reference and
  // transaction.amount before delivering value.
}
```

## Support

- Website: https://nagorikpay.com
- Email: support@nagorikpay.com
- Developer docs: https://nagorikpay.com/developers
