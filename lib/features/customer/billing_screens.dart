import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/payment_flow.dart';
import '../../src/ui/theme.dart';

class InvoicesScreen extends StatelessWidget {
  const InvoicesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Invoices')),
        body: AsyncView(
          load: () => context.app.billing.invoices(),
          builder: (c, page, _) => Pad(children: [
            if (page.items.isEmpty) const Empty('No invoices'),
            for (final i in page.items)
              Row2(
                title: i.number,
                subtitle: money(i.total),
                trailing: StatusChip(i.status),
                onTap: () => c.push(InvoiceDetailScreen(invoiceId: i.id)),
              ),
          ]),
        ),
      );
}

class InvoiceDetailScreen extends StatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final String invoiceId;
  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> with WidgetsBindingObserver {
  String _key = const Uuid().v4(); // one per payment attempt
  Provider? _provider;
  Payment? _pending;
  int _reload = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Returning from a gateway / killed mid-payment: re-verify.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _pending != null) _verify();
  }

  Future<void> _verify() async {
    final p = _pending;
    if (p == null) return;
    final r = await guard(context, () => context.app.billing.verify(p.id));
    if (r == null || !mounted) return;
    if (r.succeeded || r.failed) {
      setState(() {
        _pending = null;
        _key = const Uuid().v4();
        _reload++;
      });
      context.toast(r.succeeded ? 'Payment received' : (r.failureReason ?? 'Payment failed'));
    }
  }

  Future<void> _pay(Invoice inv) async {
    final prov = _provider;
    if (prov == null) {
      context.toast('Choose a payment method');
      return;
    }
    final p = await guard(context, () => PaymentFlow(context.app.billing).pay(
          inv, prov,
          idempotencyKey: _key,
          onManualInstructions: (text, ref) => _bankSheet(text, ref),
        ));
    if (p == null || !mounted) return;
    if (p.succeeded) {
      context.toast('Payment received');
      setState(() { _key = const Uuid().v4(); _reload++; });
    } else if (p.failed) {
      context.toast(p.failureReason ?? 'Payment failed');
      setState(() => _key = const Uuid().v4());
    } else {
      setState(() => _pending = p);
    }
  }

  void _bankSheet(String text, String ref) => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: SelectableText('Reference: $ref', style: const TextStyle(fontWeight: FontWeight.w700))),
              IconButton(
                  tooltip: 'Copy',
                  icon: const Icon(Icons.copy),
                  onPressed: () => Clipboard.setData(ClipboardData(text: ref))),
            ]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: AsyncView<List<Object>>(
          key: ValueKey(_reload),
          load: () async => [
            await context.app.billing.invoice(widget.invoiceId),
            await context.app.billing.providers(),
          ],
          builder: (c, d, _) {
            final inv = d[0] as Invoice;
            final provs = d[1] as List<Provider>;
            return Pad(children: [
              Row(children: [
                Expanded(child: Text(inv.number, style: Theme.of(c).textTheme.headlineSmall)),
                StatusChip(inv.status),
              ]),
              const SizedBox(height: 16),
              for (final l in inv.lines)
                KV('${l['description'] ?? l['label'] ?? ''}', money('${l['amount'] ?? l['total'] ?? ''}')),
              const Divider(height: 24),
              KV('Total', money(inv.total), bold: true),
              KV('Balance', money(inv.balance), bold: true),
              if (inv.payable) ...[
                const SectionTitle('Pay with'),
                RadioGroup<String>(
                  groupValue: _provider?.code,
                  onChanged: (v) {
                    if (_pending == null && v != null) {
                      setState(() => _provider = provs.firstWhere((p) => p.code == v));
                    }
                  },
                  child: Column(children: [
                    for (final p in provs)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        activeColor: C.primary,
                        value: p.code,
                        title: Text(p.name),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (_pending == null)
                  BusyButton(label: 'Pay', onPressed: () => _pay(inv))
                else ...[
                  const Text('Waiting for payment confirmation.'),
                  const SizedBox(height: 8),
                  BusyButton(label: 'Check status', onPressed: _verify),
                ],
              ],
            ]);
          },
        ),
      );
}
