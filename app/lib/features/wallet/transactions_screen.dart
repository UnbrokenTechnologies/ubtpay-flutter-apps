import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';
import '../../shared/widgets/category_icon.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  String _statusFilter = 'all';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final paymentsAsync = ref.watch(paymentsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(paymentsProvider),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Transactions',
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap any payment to view, share or download its PDF receipt.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          TextField(
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Search provider, consumer number or bill #',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 10),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in const [
                  'all',
                  'success',
                  'pending',
                  'processing',
                  'failed',
                  'refunded',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s[0].toUpperCase() + s.substring(1)),
                      selected: _statusFilter == s,
                      onSelected: (_) => setState(() => _statusFilter = s),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          paymentsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => ErrorRetryCard(
              message: 'Could not load transactions: $e',
              onRetry: () => ref.invalidate(paymentsProvider),
            ),
            data: (payments) {
              final filtered = payments.where((p) {
                if (_statusFilter != 'all' && p.status.value != _statusFilter) {
                  return false;
                }
                if (_query.isEmpty) return true;
                return (p.providerName?.toLowerCase().contains(_query) ??
                        false) ||
                    p.consumerNumber.toLowerCase().contains(_query) ||
                    p.billNumber.toLowerCase().contains(_query);
              }).toList();

              if (filtered.isEmpty) {
                return EmptyStateCard(
                  icon: Icons.receipt_long_outlined,
                  title: payments.isEmpty
                      ? 'No transactions yet'
                      : 'No matching transactions',
                  description: payments.isEmpty
                      ? 'Pay your first bill and it will show up here instantly.'
                      : 'Try clearing the search or status filter.',
                  action: payments.isEmpty
                      ? FilledButton(
                          onPressed: () => context.go('/pay'),
                          child: const Text('Pay a bill'),
                        )
                      : null,
                );
              }

              return Column(
                children: [
                  for (final p in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: UbtColors.primary.withValues(
                              alpha: 0.1,
                            ),
                            child: Icon(
                              categoryIconData(p.categoryIcon),
                              color: UbtColors.primary,
                            ),
                          ),
                          title: Text(
                            p.providerName ?? 'Biller',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${p.consumerNumber} · ${UbtFormatters.dateTime(p.createdAt)}',
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                UbtFormatters.money(p.amount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              StatusPill(
                                label: p.status.value,
                                color: p.status == PaymentStatus.success
                                    ? UbtColors.accentDeep
                                    : p.status == PaymentStatus.failed
                                    ? UbtColors.destructive
                                    : UbtColors.warning,
                              ),
                            ],
                          ),
                          onTap: () => context.push('/transactions/${p.id}'),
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
