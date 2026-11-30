import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../repos/repos.dart';

/// Only POST /payments/verify/ can mark a payment succeeded; a gateway's own
/// success page proves nothing.
class PaymentFlow {
  PaymentFlow(this.billing);
  final BillingRepository billing;

  Future<Payment> pay(
    Invoice invoice,
    Provider provider, {
    required String idempotencyKey,
    String? amount,
    required void Function(String text, String reference) onManualInstructions,
  }) async {
    final p = await billing.initiate(invoice.id, provider.code,
        amount: amount, idempotencyKey: idempotencyKey);
    if (p.succeeded || p.failed) return p;
    final d = p.providerData;
    switch (d['type']) {
      case 'manual':
        onManualInstructions('${d['instructions'] ?? ''}', '${d['reference'] ?? p.str('reference') ?? ''}');
        return p;
      case 'redirect':
        final url = d['url']?.toString();
        if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        return p; // caller re-verifies when the user comes back
      default:
        return billing.verify(p.id);
    }
  }
}
