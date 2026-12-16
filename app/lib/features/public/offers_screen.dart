import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marketing = ref.watch(publicMarketingProvider);
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Offers & Coupons')),
      body: SafeArea(
        child: marketing.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: ErrorRetryCard(
              message: 'Could not load offers: $e',
              onRetry: () => ref.invalidate(publicMarketingProvider),
            ),
          ),
          data: (bundle) {
            final offers = bundle.offers
                .where(
                  (o) => UbtFormatters.isCurrentPromotion(
                    isActive: o.isActive,
                    validTill: o.validTill,
                  ),
                )
                .toList();
            final coupons = bundle.coupons
                .where(
                  (c) => UbtFormatters.isCurrentPromotion(
                    isActive: c.isActive,
                    validTill: c.validTill,
                  ),
                )
                .toList();

            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(publicMarketingProvider),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const SectionHeader(
                    title: 'Current offers',
                    subtitle:
                        'Cashback is credited to your wallet as soon as payment succeeds.',
                  ),
                  const SizedBox(height: 10),
                  if (offers.isEmpty)
                    const EmptyStateCard(
                      icon: Icons.local_offer_outlined,
                      title: 'No active campaigns right now',
                    )
                  else
                    for (final o in offers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                StatusPill(
                                  label: o.badge,
                                  color: UbtColors.accentDeep,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  o.title,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  o.description,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                if (o.validTill != null &&
                                    o.validTill!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Valid till ${o.validTill}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                ],
                                if (o.categorySlug != null &&
                                    o.categorySlug!.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: () => context.push(
                                      auth.isAuthenticated
                                          ? '/pay?category=${o.categorySlug}'
                                          : '/auth?mode=register',
                                    ),
                                    child: const Text('Grab this offer'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'Coupon codes'),
                  const SizedBox(height: 10),
                  if (coupons.isEmpty)
                    const EmptyStateCard(
                      icon: Icons.confirmation_number_outlined,
                      title: 'No coupon codes are live',
                    )
                  else
                    for (final c in coupons)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: UbtColors.primary.withValues(
                                          alpha: 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        c.code,
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontWeight: FontWeight.w800,
                                          color: UbtColors.primary,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'Copy code',
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: c.code),
                                        );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text('Copied ${c.code}'),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  c.title,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  c.description,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Min. bill ${UbtFormatters.money(c.minAmount)} · Max cashback ${UbtFormatters.money(c.maxCashback)}',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
