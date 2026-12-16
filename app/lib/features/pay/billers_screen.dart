import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';
import '../../shared/widgets/category_icon.dart';

class BillersScreen extends ConsumerWidget {
  const BillersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billersAsync = ref.watch(savedBillersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved billers')),
      body: SafeArea(
        child: billersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: ErrorRetryCard(
              message: 'Could not load saved billers: $e',
              onRetry: () => ref.invalidate(savedBillersProvider),
            ),
          ),
          data: (billers) {
            if (billers.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: EmptyStateCard(
                    icon: Icons.bookmark_outline,
                    title: 'No saved billers yet',
                    description:
                        'Tick "Save this biller" while paying and it will appear here.',
                    action: FilledButton(
                      onPressed: () => context.go('/pay'),
                      child: const Text('Pay a bill'),
                    ),
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: billers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final b = billers[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: UbtColors.primary.withValues(alpha: 0.1),
                      child: Icon(
                        categoryIconData(b.categoryIcon),
                        color: UbtColors.primary,
                      ),
                    ),
                    title: Text(
                      b.nickname,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${b.providerName ?? ''} · ${b.consumerNumber}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Toggle favourite',
                          icon: Icon(
                            b.isFavorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: b.isFavorite ? UbtColors.warning : null,
                          ),
                          onPressed: () async {
                            await ref
                                .read(billPayRepositoryProvider)
                                .toggleFavoriteBiller(
                                  id: b.id,
                                  value: !b.isFavorite,
                                );
                            ref.invalidate(savedBillersProvider);
                          },
                        ),
                        IconButton(
                          tooltip: 'Remove biller',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: UbtColors.destructive,
                          ),
                          onPressed: () async {
                            await ref
                                .read(billPayRepositoryProvider)
                                .deleteSavedBiller(b.id);
                            ref.invalidate(savedBillersProvider);
                          },
                        ),
                        FilledButton.tonal(
                          onPressed: () => context.push(
                            '/pay/${b.providerId}?consumer=${Uri.encodeComponent(b.consumerNumber)}',
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('Pay'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
