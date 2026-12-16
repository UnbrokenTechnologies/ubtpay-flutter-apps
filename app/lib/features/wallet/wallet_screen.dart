import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  final _amountCtrl = TextEditingController();
  bool _paying = false;
  Razorpay? _razorpay;
  Completer<PaymentSuccessResponse>? _completer;

  static const _presets = [500, 1000, 2000, 5000];

  @override
  void dispose() {
    _razorpay?.clear();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _ensureRazorpay() {
    if (_razorpay != null) return;
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      if (_completer != null && !_completer!.isCompleted) {
        _completer!.complete(r);
      }
    });
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (_completer != null && !_completer!.isCompleted) {
        _completer!.completeError(Exception(r.message ?? 'Payment cancelled.'));
      }
    });
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {});
  }

  Future<void> _topUp() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount < 10 || amount > 100000 || _paying) return;

    final config = ref.read(appConfigProvider);
    final profile = ref.read(profileProvider).valueOrNull;
    final repo = ref.read(billPayRepositoryProvider);

    setState(() => _paying = true);
    try {
      final order = await repo.createRazorpayTopupCheckout(amount: amount);

      String orderId = order.orderId;
      String payId;
      String signature;

      if (config.isDemo) {
        payId = 'pay_demo_${DateTime.now().millisecondsSinceEpoch}';
        signature = 'demo_sig';
      } else if (kIsWeb) {
        throw Exception(
          'Native Razorpay checkout runs in the Android app. Use Android to complete Razorpay payments.',
        );
      } else {
        _ensureRazorpay();
        _completer = Completer<PaymentSuccessResponse>();
        _razorpay!.open({
          'key': order.keyId,
          'amount': order.amountPaise,
          'currency': order.currency,
          'name': 'UBT Pay',
          'description': 'Wallet recharge',
          'order_id': order.orderId,
          'prefill': {
            'name': profile?.fullName ?? '',
            'email': profile?.email ?? '',
            'contact': profile?.mobileNumber ?? '',
          },
          'theme': {'color': '#0057FF'},
        });
        final resp = await _completer!.future;
        orderId = resp.orderId ?? order.orderId;
        payId = resp.paymentId ?? '';
        signature = resp.signature ?? '';
      }

      await repo.verifyRazorpayPayment(
        orderId: orderId,
        paymentId: payId,
        signature: signature,
      );
      _amountCtrl.clear();
      ref.invalidate(walletProvider);
      ref.invalidate(walletTxnsProvider);
      ref.invalidate(notificationsProvider);
      ref
          .read(securityLocationTrackerProvider)
          .captureAndStore(
            event: 'topup_security_location',
            force: true,
            requestPermission: false,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${UbtFormatters.money(amount)} added to your wallet'),
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(walletProvider);
    final txnsAsync = ref.watch(walletTxnsProvider);
    final wallet = walletAsync.valueOrNull;
    final val = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final valid = val >= 10 && val <= 100000;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(walletProvider);
        ref.invalidate(walletTxnsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Wallet',
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 4),
          Text(
            'Money and cashback in one balance, spendable on any bill.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),

          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.sizeOf(context).width > 560 ? 3 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.28,
            children: [
              StatCard(
                label: 'Main balance',
                value: UbtFormatters.money(wallet?.balance ?? 0),
                hint: 'Available now',
                icon: Icons.account_balance_wallet_outlined,
                tone: StatTone.brand,
              ),
              StatCard(
                label: 'Cashback balance',
                value: UbtFormatters.money(wallet?.cashbackBalance ?? 0),
                hint: 'Spendable on bills',
                icon: Icons.percent_rounded,
                tone: StatTone.accent,
              ),
              StatCard(
                label: 'Reward points',
                value: '${wallet?.rewardPoints ?? 0}',
                hint: 'Earned on every payment',
                icon: Icons.auto_awesome_outlined,
              ),
            ],
          ),
          const SizedBox(height: 18),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Add money',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const StatusPill(
                        label: 'Razorpay',
                        color: UbtColors.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in _presets)
                        OutlinedButton(
                          onPressed: () =>
                              setState(() => _amountCtrl.text = '$p'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                          ),
                          child: Text(UbtFormatters.money(p, compact: true)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Amount (₹10 – ₹1,00,000)',
                      hintText: '1000',
                      prefixText: '₹ ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: (!valid || _paying) ? null : _topUp,
                    child: _paying
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Pay with Razorpay'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),

          const SectionHeader(
            title: 'Wallet history',
            subtitle: 'Every credit and debit on your wallet.',
          ),
          const SizedBox(height: 10),
          txnsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => ErrorRetryCard(
              message: 'Could not load wallet history: $e',
              onRetry: () => ref.invalidate(walletTxnsProvider),
            ),
            data: (txns) {
              if (txns.isEmpty) {
                return const EmptyStateCard(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'No wallet activity yet',
                  description:
                      'Add money to your wallet and your history will start here.',
                );
              }
              return Column(
                children: [
                  for (final t in txns)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                (t.isCredit
                                        ? UbtColors.accent
                                        : UbtColors.primary)
                                    .withValues(alpha: 0.12),
                            child: Icon(
                              t.isCredit
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              color: t.isCredit
                                  ? UbtColors.accentDeep
                                  : UbtColors.primary,
                            ),
                          ),
                          title: Text(
                            t.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(UbtFormatters.dateTime(t.createdAt)),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${t.isCredit ? '+' : '−'}${UbtFormatters.money(t.amount)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: t.isCredit
                                      ? UbtColors.accentDeep
                                      : null,
                                ),
                              ),
                              Text(
                                'Bal ${UbtFormatters.money(t.balanceAfter)}',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
