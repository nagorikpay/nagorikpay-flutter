import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Outcome of a NagorikPay checkout opened in [NagorikPayCheckoutPage].
enum NagorikPayCheckoutResult { success, cancelled, closed }

/// Full-screen WebView page that opens a NagorikPay `payment_url` and
/// detects when the checkout redirects to your success or cancel URL.
///
/// ```dart
/// final result = await Navigator.push<NagorikPayCheckoutResult>(
///   context,
///   MaterialPageRoute(
///     builder: (_) => NagorikPayCheckoutPage(
///       paymentUrl: payment.paymentUrl,
///       successUrl: 'https://your-site.com/payment/success',
///       cancelUrl: 'https://your-site.com/payment/cancel',
///     ),
///   ),
/// );
/// ```
///
/// A [NagorikPayCheckoutResult.success] only means the customer finished
/// checkout in the WebView. Always confirm the payment on your backend
/// (webhook + server-to-server verification) before delivering value.
class NagorikPayCheckoutPage extends StatefulWidget {
  const NagorikPayCheckoutPage({
    super.key,
    required this.paymentUrl,
    required this.successUrl,
    required this.cancelUrl,
    this.title = 'NagorikPay',
  });

  final String paymentUrl;
  final String successUrl;
  final String cancelUrl;
  final String title;

  @override
  State<NagorikPayCheckoutPage> createState() => _NagorikPayCheckoutPageState();
}

class _NagorikPayCheckoutPageState extends State<NagorikPayCheckoutPage> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (_checkResult(url)) return;
            setState(() => _loading = true);
          },
          onPageFinished: (url) {
            if (_checkResult(url)) return;
            setState(() => _loading = false);
          },
          onNavigationRequest: (request) {
            return _checkResult(request.url)
                ? NavigationDecision.prevent
                : NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.paymentUrl));
  }

  /// Returns true if [url] is the success/cancel redirect and the page
  /// has been popped with the matching result.
  bool _checkResult(String url) {
    if (_finished) return true;

    NagorikPayCheckoutResult? result;
    if (_matches(url, widget.successUrl)) {
      result = NagorikPayCheckoutResult.success;
    } else if (_matches(url, widget.cancelUrl)) {
      result = NagorikPayCheckoutResult.cancelled;
    }

    if (result == null) return false;

    _finished = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
    return true;
  }

  bool _matches(String url, String target) {
    final uri = Uri.tryParse(url);
    final targetUri = Uri.tryParse(target);
    if (uri == null || targetUri == null) return url.startsWith(target);

    return uri.scheme == targetUri.scheme &&
        uri.host == targetUri.host &&
        uri.path == targetUri.path;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () =>
              Navigator.of(context).pop(NagorikPayCheckoutResult.closed),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
