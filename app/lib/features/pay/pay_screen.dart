import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';
import '../../shared/widgets/category_icon.dart';

class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({super.key, this.initialCategorySlug});

  final String? initialCategorySlug;

  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> {
  String? _selectedSlug;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedSlug = widget.initialCategorySlug;
  }

  @override
  void didUpdateWidget(covariant PayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategorySlug != null &&
        widget.initialCategorySlug != oldWidget.initialCategorySlug) {
      _selectedSlug = widget.initialCategorySlug;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final marketingAsync = ref.watch(publicMarketingProvider);
    final billers = ref.watch(savedBillersProvider).valueOrNull ?? [];

    return marketingAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ErrorRetryCard(
            message: 'Could not load bill categories: $e',
            onRetry: () => ref.invalidate(publicMarketingProvider),
          ),
        ),
      ),
      data: (bundle) {
        final categories = bundle.categories.where((c) => c.isActive).toList();
        final activeCat = _selectedSlug != null
            ? categories.where((c) => c.slug == _selectedSlug).firstOrNull
            : categories.firstOrNull;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Pay a bill',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontSize: 22),
            ),
            const SizedBox(height: 4),
            Text(
              'Pick a category, choose your biller and fetch your statement.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),

            if (billers.isNotEmpty) ...[
              SectionHeader(
                title: 'Saved billers',
                action: TextButton(
                  onPressed: () => context.push('/billers'),
                  child: const Text('Manage'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: billers.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    final b = billers[i];
                    return SizedBox(
                      width: 220,
                      child: Card(
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            categoryIconData(b.categoryIcon),
                            color: UbtColors.primary,
                          ),
                          title: Text(
                            b.nickname,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(b.consumerNumber, maxLines: 1),
                          onTap: () => context.push(
                            '/pay/${b.providerId}?consumer=${Uri.encodeComponent(b.consumerNumber)}',
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
            ],

            const SectionHeader(title: 'Categories'),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: categories.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 120,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.95,
              ),
              itemBuilder: (context, i) {
                final cat = categories[i];
                final isSelected = activeCat?.id == cat.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() {
                    _selectedSlug = cat.slug;
                    _searchCtrl.clear();
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : (Theme.of(context).brightness == Brightness.dark
                                  ? UbtColors.borderDark
                                  : UbtColors.borderLight),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          categoryIconData(cat.icon),
                          color: isSelected ? Colors.white : UbtColors.primary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          cat.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? Colors.white : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),

            if (activeCat != null) ...[
              SectionHeader(
                title: '${activeCat.name} billers',
                subtitle: activeCat.description,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search billers',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 12),
              _ProviderList(categoryId: activeCat.id, query: _searchCtrl.text),
            ],
          ],
        );
      },
    );
  }
}

class _ProviderList extends ConsumerWidget {
  const _ProviderList({required this.categoryId, required this.query});

  final String categoryId;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providersAsync = ref.watch(providersByCategoryProvider(categoryId));
    return providersAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (e, _) => ErrorRetryCard(
        message: 'Could not load providers: $e',
        onRetry: () => ref.invalidate(providersByCategoryProvider(categoryId)),
      ),
      data: (providers) {
        final q = query.trim().toLowerCase();
        final filtered = providers
            .where(
              (p) =>
                  p.name.toLowerCase().contains(q) ||
                  p.region.toLowerCase().contains(q),
            )
            .toList();
        if (filtered.isEmpty) {
          return const EmptyStateCard(
            icon: Icons.search_off_rounded,
            title: 'No billers match that search',
            description: 'Try a different name or clear the search.',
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
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(p.region),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/pay/${p.id}'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
