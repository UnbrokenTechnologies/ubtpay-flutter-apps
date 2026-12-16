import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class CashbackScreen extends ConsumerWidget {
  const CashbackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).valueOrNull;
    final rulesAsync = ref.watch(cashbackRulesProvider);
    final txnsAsync = ref.watch(cashbackTxnsProvider);
    final txns = txnsAsync.valueOrNull ?? [];
    final lifetime = txns.fold<double>(0, (s, t) => s + t.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Cashback')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(walletProvider);
            ref.invalidate(cashbackRulesProvider);
            ref.invalidate(cashbackTxnsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'Cashback balance',
                      value: UbtFormatters.money(wallet?.cashbackBalance ?? 0),
                      tone: StatTone.accent,
                      icon: Icons.percent_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatCard(
                      label: 'Lifetime cashback',
                      value: UbtFormatters.money(lifetime),
                      hint: '${txns.length} credit(s)',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Current cashback rules'),
              const SizedBox(height: 8),
              rulesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ErrorRetryCard(
                  message: 'Could not load rules: $e',
                  onRetry: () => ref.invalidate(cashbackRulesProvider),
                ),
                data: (rules) => Column(
                  children: [
                    for (final r in rules)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              r.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${r.cashbackType == 'percentage' ? '${r.value}% back' : '${UbtFormatters.money(r.value)} back'} · max ${UbtFormatters.money(r.maxCashback)} · min bill ${UbtFormatters.money(r.minAmount)}',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Cashback history'),
              const SizedBox(height: 8),
              if (txns.isEmpty)
                const EmptyStateCard(
                  icon: Icons.percent_rounded,
                  title: 'No cashback yet',
                  description:
                      'Pay a bill and your cashback lands here the same second.',
                )
              else
                for (final t in txns)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        title: Text(t.description),
                        subtitle: Text(UbtFormatters.dateTime(t.createdAt)),
                        trailing: Text(
                          '+${UbtFormatters.money(t.amount)}',
                          style: const TextStyle(
                            color: UbtColors.accentDeep,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
