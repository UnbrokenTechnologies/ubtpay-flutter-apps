import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({
    super.key,
    required this.paymentId,
    this.justPaid = false,
  });

  final String paymentId;
  final bool justPaid;

  Future<Uint8List> _buildPdfBytes(
    BillPaymentModel p,
    PaymentReceiptModel? r,
  ) async {
    final doc = pw.Document();
    final receiptNo = r?.receiptNumber ?? p.id.substring(0, 8).toUpperCase();
    doc.addPage(
      pw.Page(
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'UBT Pay — Payment Receipt',
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 16),
            ...[
              ['Receipt number', receiptNo],
              ['Status', p.status.value.toUpperCase()],
              ['Biller', p.providerName ?? '—'],
              ['Category', p.categoryName ?? '—'],
              ['Customer', p.customerName],
              ['Consumer number', p.consumerNumber],
              ['Bill number', p.billNumber],
              [
                'Due date',
                p.dueDate != null ? UbtFormatters.shortDate(p.dueDate) : '—',
              ],
              ['Paid on', UbtFormatters.dateTime(p.paidAt ?? p.createdAt)],
              ['Amount', UbtFormatters.money(p.amount)],
              ['Cashback', UbtFormatters.money(p.cashbackAmount)],
              ['Payment method', p.paymentMethod],
            ].map(
              (pair) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [pw.Text(pair[0]), pw.Text(pair[1])],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentAsync = ref.watch(paymentDetailProvider(paymentId));
    final receiptAsync = ref.watch(receiptDetailProvider(paymentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Payment receipt')),
      body: SafeArea(
        child: paymentAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: ErrorRetryCard(
              message: 'Could not load receipt: $e',
              onRetry: () => ref.invalidate(paymentDetailProvider(paymentId)),
            ),
          ),
          data: (payment) {
            if (payment == null) {
              return const Center(
                child: Text('This transaction was not found.'),
              );
            }
            final receipt = receiptAsync.valueOrNull;
            final receiptNo =
                receipt?.receiptNumber ??
                payment.id.substring(0, 8).toUpperCase();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (justPaid)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: UbtColors.accentGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          size: 46,
                          color: Color(0xFF062814),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Payment successful',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF062814),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${UbtFormatters.money(payment.amount)} paid to ${payment.providerName ?? ''}',
                          style: const TextStyle(color: Color(0xFF062814)),
                        ),
                      ],
                    ),
                  ),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Receipt',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  receiptNo,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            StatusPill(
                              label: payment.status.value,
                              color: payment.status == PaymentStatus.success
                                  ? UbtColors.accentDeep
                                  : UbtColors.warning,
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        _Line('Biller', payment.providerName ?? '—'),
                        _Line('Category', payment.categoryName ?? '—'),
                        _Line('Customer', payment.customerName),
                        _Line('Consumer number', payment.consumerNumber),
                        _Line('Bill number', payment.billNumber),
                        _Line(
                          'Due date',
                          payment.dueDate != null
                              ? UbtFormatters.shortDate(payment.dueDate)
                              : '—',
                        ),
                        _Line(
                          'Paid on',
                          UbtFormatters.dateTime(
                            payment.paidAt ?? payment.createdAt,
                          ),
                        ),
                        _Line('Method', payment.paymentMethod),
                        _Line(
                          'Cashback earned',
                          UbtFormatters.money(payment.cashbackAmount),
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Amount paid',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              UbtFormatters.money(payment.amount),
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontSize: 22),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        final bytes = await _buildPdfBytes(payment, receipt);
                        await Printing.sharePdf(
                          bytes: bytes,
                          filename: 'ubtpay-receipt-$receiptNo.pdf',
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Export PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Share.share(
                        'UBT Pay Receipt $receiptNo: ${UbtFormatters.money(payment.amount)} paid to ${payment.providerName ?? ''} (${payment.consumerNumber})',
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share summary'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/pay/${payment.providerId}?consumer=${Uri.encodeComponent(payment.consumerNumber)}',
                      ),
                      icon: const Icon(Icons.repeat_rounded),
                      label: const Text('Repeat payment'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.k, this.v);
  final String k;
  final String v;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
