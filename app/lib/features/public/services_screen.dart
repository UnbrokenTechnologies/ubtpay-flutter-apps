import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';
import '../../shared/widgets/category_icon.dart';

class ServicesScreen extends ConsumerWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marketing = ref.watch(publicMarketingProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Services')),
      body: SafeArea(
        child: marketing.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ErrorRetryCard(
                message: 'Could not load services: $e',
                onRetry: () => ref.invalidate(publicMarketingProvider),
              ),
            ),
          ),
          data: (bundle) {
            final cats = bundle.categories.where((c) => c.isActive).toList();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Every utility bill payment service in one place',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  'Select any category to view supported billers, required consumer field and cashback rules.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: UbtColors.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            categoryIconData(c.icon),
                            color: UbtColors.primary,
                          ),
                        ),
                        title: Text(
                          c.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${c.description} • Field: ${c.consumerLabel}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/services/${c.slug}'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class ServiceDetailScreen extends ConsumerWidget {
  const ServiceDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marketing = ref.watch(publicMarketingProvider);
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text('Service: $slug')),
      body: SafeArea(
        child: marketing.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: ErrorRetryCard(
              message: 'Could not load service: $e',
              onRetry: () => ref.invalidate(publicMarketingProvider),
            ),
          ),
          data: (bundle) {
            final cat = bundle.categories
                .where((c) => c.slug == slug)
                .firstOrNull;
            if (cat == null) {
              return EmptyStateCard(
                icon: Icons.search_off_rounded,
                title: 'Service not found',
                description: 'No active service matches "$slug".',
                action: FilledButton(
                  onPressed: () => context.go('/services'),
                  child: const Text('Browse all services'),
                ),
              );
            }
            final providersAsync = ref.watch(
              providersByCategoryProvider(cat.id),
            );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: UbtColors.primary.withValues(
                                alpha: 0.12,
                              ),
                              child: Icon(
                                categoryIconData(cat.icon),
                                color: UbtColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cat.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                  Text(
                                    cat.description,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Required input: ${cat.consumerLabel}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => context.push(
                              auth.isAuthenticated
                                  ? '/pay?category=${cat.slug}'
                                  : '/auth?mode=login',
                            ),
                            child: Text(
                              auth.isAuthenticated
                                  ? 'Pay ${cat.name} bill'
                                  : 'Sign in to pay ${cat.name}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const SectionHeader(title: 'Supported billers'),
                const SizedBox(height: 10),
                providersAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => ErrorRetryCard(
                    message: 'Could not load providers: $e',
                    onRetry: () =>
                        ref.invalidate(providersByCategoryProvider(cat.id)),
                  ),
                  data: (providers) {
                    if (providers.isEmpty) {
                      return const EmptyStateCard(
                        icon: Icons.storefront_outlined,
                        title: 'No active billers',
                      );
                    }
                    return Column(
                      children: [
                        for (final p in providers)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: UbtColors.primarySoftLight,
                                  child: Text(
                                    p.logoText.isNotEmpty
                                        ? p.logoText
                                        : p.code.substring(0, 2),
                                    style: const TextStyle(
                                      color: UbtColors.primary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text('${p.code} • ${p.region}'),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
