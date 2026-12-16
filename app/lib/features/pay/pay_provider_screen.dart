import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

enum PayMethod { wallet, razorpay }

class PayProviderScreen extends ConsumerStatefulWidget {
  const PayProviderScreen({
    super.key,
    required this.providerId,
    this.initialConsumer,
  });

  final String providerId;
  final String? initialConsumer;

  @override
  ConsumerState<PayProviderScreen> createState() => _PayProviderScreenState();
}

class _PayProviderScreenState extends ConsumerState<PayProviderScreen> {
  final _consumerCtrl = TextEditingController();
  final _nicknameCtrl = TextEditingController();
  FetchedBillModel? _bill;
  bool _fetching = false;
  bool _paying = false;
  bool _saveBiller = false;
  PayMethod _method = PayMethod.wallet;
  String? _fetchError;
  Razorpay? _razorpay;
  Completer<PaymentSuccessResponse>? _rzpCompleter;

  @override
  void initState() {
    super.initState();
    if (widget.initialConsumer != null && widget.initialConsumer!.isNotEmpty) {
      _consumerCtrl.text = widget.initialConsumer!.toUpperCase();
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchBill());
    }
  }

  @override
  void dispose() {
    _razorpay?.clear();
    _consumerCtrl.dispose();
    _nicknameCtrl.dispose();
    super.dispose();
  }

  void _initRazorpay() {
    if (_razorpay != null) return;
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse res) {
      if (_rzpCompleter != null && !_rzpCompleter!.isCompleted) {
        _rzpCompleter!.complete(res);
      }
    });
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse res) {
      if (_rzpCompleter != null && !_rzpCompleter!.isCompleted) {
        _rzpCompleter!.completeError(
          Exception(res.message ?? 'Payment cancelled or failed.'),
        );
      }
    });
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {});
  }

  Future<void> _fetchBill({String? categorySlug}) async {
    final err = UbtFormatters.validateConsumerNumber(
      _consumerCtrl.text,
      categorySlug: categorySlug,
    );
    if (err != null) {
      setState(() => _fetchError = err);
      return;
    }
    setState(() {
      _fetching = true;
      _fetchError = null;
      _bill = null;
    });
    try {
      final result = await ref
          .read(billPayRepositoryProvider)
          .fetchBill(
            providerId: widget.providerId,
            consumerNumber: _consumerCtrl.text.trim().toUpperCase(),
          );
      if (!mounted) return;
      setState(() {
        _bill = result;
        if (_nicknameCtrl.text.trim().isEmpty) {
          final tail = result.consumerNumber.length >= 4
              ? result.consumerNumber.substring(
                  result.consumerNumber.length - 4,
                )
              : result.consumerNumber;
          _nicknameCtrl.text = '${result.categoryName} — $tail';
        }
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _fetchError = e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _saveBillerIfRequested(
    ProviderModel provider,
    FetchedBillModel bill,
  ) async {
    if (!_saveBiller) return;
    try {
      await ref
          .read(billPayRepositoryProvider)
          .saveBiller(
            providerId: provider.id,
            categoryId: provider.categoryId,
            consumerNumber: bill.consumerNumber,
            nickname: _nicknameCtrl.text.trim().isNotEmpty
                ? _nicknameCtrl.text.trim()
                : provider.name,
          );
      ref.invalidate(savedBillersProvider);
    } catch (_) {
      // Duplicate saved biller constraint should not abort a successful payment receipt.
    }
  }

  Future<void> _confirmAndPay(ProviderModel provider) async {
    final bill = _bill;
    if (bill == null || _paying) return;

    final config = ref.read(appConfigProvider);
    final profile = ref.read(profileProvider).valueOrNull;

    setState(() => _paying = true);
    try {
      final repo = ref.read(billPayRepositoryProvider);
      if (_method == PayMethod.wallet) {
        final key = '${provider.id}:${bill.consumerNumber}:${bill.billNumber}';
        final paymentId = await repo.payBillWithWallet(
          providerId: provider.id,
          consumerNumber: bill.consumerNumber,
          idempotencyKey: key,
        );
        await _saveBillerIfRequested(provider, bill);
        _refreshAccountProviders();
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Payment successful')));
        context.go('/transactions/$paymentId?success=true');
        return;
      }

      // Razorpay gateway checkout
      final order = await repo.createRazorpayBillCheckout(
        providerId: provider.id,
        consumerNumber: bill.consumerNumber,
      );

      String rzpOrderId = order.orderId;
      String rzpPayId;
      String rzpSig;

      if (config.isDemo) {
        rzpPayId = 'pay_demo_${DateTime.now().millisecondsSinceEpoch}';
        rzpSig = 'demo_sig';
      } else if (kIsWeb) {
        throw Exception(
          'Native Razorpay checkout runs in the Android app. Use Android to complete Razorpay payments.',
        );
      } else {
        _initRazorpay();
        _rzpCompleter = Completer<PaymentSuccessResponse>();
        _razorpay!.open({
          'key': order.keyId,
          'amount': order.amountPaise,
          'currency': order.currency,
          'name': 'UBT Pay',
          'description': '${provider.name} • ${bill.consumerNumber}',
          'order_id': order.orderId,
          'prefill': {
            'name': profile?.fullName ?? '',
            'email': profile?.email ?? '',
            'contact': profile?.mobileNumber ?? '',
          },
          'theme': {'color': '#0057FF'},
        });
        final resp = await _rzpCompleter!.future;
        rzpOrderId = resp.orderId ?? order.orderId;
        rzpPayId = resp.paymentId ?? '';
        rzpSig = resp.signature ?? '';
      }

      final verified = await repo.verifyRazorpayPayment(
        orderId: rzpOrderId,
        paymentId: rzpPayId,
        signature: rzpSig,
      );
      await _saveBillerIfRequested(provider, bill);
      _refreshAccountProviders();

      if (!mounted) return;
      if (!verified.billPaid) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              verified.message ??
                  'Gateway captured; awaiting biller confirmation.',
            ),
          ),
        );
        context.go('/wallet');
      } else if (verified.paymentId != null) {
        context.go('/transactions/${verified.paymentId}?success=true');
      } else {
        context.go('/history');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  void _refreshAccountProviders() {
    ref.invalidate(walletProvider);
    ref
        .read(securityLocationTrackerProvider)
        .captureAndStore(
          event: 'payment_security_location',
          force: true,
          requestPermission: false,
        );
    ref.invalidate(walletTxnsProvider);
    ref.invalidate(paymentsProvider);
    ref.invalidate(cashbackTxnsProvider);
    ref.invalidate(notificationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final providerAsync = ref.watch(providerDetailProvider(widget.providerId));
    final wallet = ref.watch(walletProvider).valueOrNull;
    final profile = ref.watch(profileProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Fetch & pay bill')),
      body: SafeArea(
        child: providerAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: ErrorRetryCard(
              message: 'Could not load provider: $e',
              onRetry: () =>
                  ref.invalidate(providerDetailProvider(widget.providerId)),
            ),
          ),
          data: (provider) {
            if (provider == null) {
              return const Center(
                child: Text('This biller is no longer available.'),
              );
            }
            final label = provider.consumerLabel ?? 'Consumer number';
            final spendable = wallet?.totalSpendable ?? 0;
            final insufficient = _bill != null && spendable < _bill!.amount;
            final needsKyc = profile?.kycStatus != KycStatus.verified;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SizedBox(height: 2),
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: UbtColors.primarySoftLight,
                      child: Text(
                        provider.logoText.isNotEmpty ? provider.logoText : 'UB',
                        style: const TextStyle(
                          color: UbtColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    title: Text(
                      provider.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${provider.categoryName ?? ''} · ${provider.region}',
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _consumerCtrl,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: 32,
                          onChanged: (_) => setState(() {
                            _bill = null;
                            _fetchError = null;
                          }),
                          decoration: InputDecoration(
                            hintText: 'Enter your ${label.toLowerCase()}',
                            helperText:
                                'Letters, numbers, hyphens and slashes only.',
                            counterText: '',
                          ),
                        ),
                        if (_fetchError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _fetchError!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _fetching
                              ? null
                              : () => _fetchBill(
                                  categorySlug: provider.categorySlug,
                                ),
                          child: _fetching
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Fetch bill'),
                        ),
                      ],
                    ),
                  ),
                ),

                if (_bill != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Bill details',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              StatusPill(
                                label: _bill!.billPeriod,
                                color: UbtColors.primary,
                              ),
                            ],
                          ),
                          const Divider(height: 22),
                          _RowItem('Customer name', _bill!.customerName),
                          _RowItem(label, _bill!.consumerNumber),
                          _RowItem('Bill number', _bill!.billNumber),
                          _RowItem(
                            'Due date',
                            UbtFormatters.shortDate(_bill!.dueDate),
                          ),
                          const Divider(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Amount payable',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                UbtFormatters.money(_bill!.amount),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(fontSize: 22),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Payment option',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          RadioGroup<PayMethod>(
                            groupValue: _method,
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _method = v);
                              }
                            },
                            child: Column(
                              children: [
                                RadioListTile<PayMethod>(
                                  contentPadding: EdgeInsets.zero,
                                  value: PayMethod.wallet,
                                  title: const Text('UBT Pay wallet'),
                                  subtitle: Text(
                                    'Balance ${UbtFormatters.money(spendable)}'
                                    '${insufficient
                                        ? ' • not enough'
                                        : needsKyc
                                        ? ' • KYC required'
                                        : ' • instant'}',
                                  ),
                                ),
                                RadioListTile<PayMethod>(
                                  contentPadding: EdgeInsets.zero,
                                  value: PayMethod.razorpay,
                                  title: const Text('Razorpay gateway'),
                                  subtitle: const Text(
                                    'UPI, cards, net banking & wallets',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _saveBiller,
                            onChanged: (v) =>
                                setState(() => _saveBiller = v ?? false),
                            title: const Text(
                              'Save this biller for faster payments',
                            ),
                          ),
                          if (_saveBiller) ...[
                            const SizedBox(height: 6),
                            TextField(
                              controller: _nicknameCtrl,
                              maxLength: 60,
                              decoration: const InputDecoration(
                                labelText: 'Nickname (e.g. Home electricity)',
                                counterText: '',
                              ),
                            ),
                          ],
                          if (_method == PayMethod.wallet && insufficient) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: UbtColors.destructiveSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Short by ${UbtFormatters.money(_bill!.amount - spendable)}. Switch to Razorpay or add money.',
                                      style: const TextStyle(
                                        color: UbtColors.destructive,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => context.go('/wallet'),
                                    child: const Text('Add money'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_method == PayMethod.wallet && needsKyc) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: UbtColors.warningSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'KYC verification is required for wallet payments. Verify KYC or use Razorpay.',
                                      style: TextStyle(
                                        color: Color(0xFF92400E),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => context.push('/kyc'),
                                    child: const Text('Verify KYC'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed:
                                (_paying ||
                                    (_method == PayMethod.wallet &&
                                        (insufficient || needsKyc)))
                                ? null
                                : () => _confirmAndPay(provider),
                            child: _paying
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    '${_method == PayMethod.razorpay ? 'Pay via Razorpay' : 'Pay'} ${UbtFormatters.money(_bill!.amount)}',
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
