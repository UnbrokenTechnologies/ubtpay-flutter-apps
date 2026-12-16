import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';
import '../../shared/widgets/category_icon.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final walletAsync = ref.watch(walletProvider);
    final paymentsAsync = ref.watch(paymentsProvider);
    final marketingAsync = ref.watch(publicMarketingProvider);
    final billers = ref.watch(savedBillersProvider).valueOrNull ?? [];
    final reminders = ref.watch(remindersProvider).valueOrNull ?? [];
    final firstName = (profile?.fullName ?? '').trim().split(' ').first;
    final greetingName = firstName.isEmpty ? 'there' : firstName;

    final now = DateTime.now();
    final payments = paymentsAsync.valueOrNull ?? [];
    final monthPayments = payments
        .where(
          (p) => p.createdAt.month == now.month && p.createdAt.year == now.year,
        )
        .toList();
    final monthSpend = monthPayments.fold<double>(0, (s, p) => s + p.amount);
    final monthCashback = monthPayments.fold<double>(
      0,
      (s, p) => s + p.cashbackAmount,
    );
    final wallet = walletAsync.valueOrNull;
    final marketing = marketingAsync.valueOrNull;
    final categories = (marketing?.categories ?? [])
        .where((c) => c.isActive)
        .toList();
    final offers = (marketing?.offers ?? [])
        .where(
          (o) => UbtFormatters.isCurrentPromotion(
            isActive: o.isActive,
            validTill: o.validTill,
          ),
        )
        .toList();

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(profileProvider);
        ref.invalidate(walletProvider);
        ref.invalidate(paymentsProvider);
        ref.invalidate(savedBillersProvider);
        ref.invalidate(remindersProvider);
        ref.invalidate(notificationsProvider);
        ref.invalidate(publicMarketingProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Hi $greetingName',
                          style: Theme.of(
                            context,
                          ).textTheme.headlineMedium?.copyWith(fontSize: 22),
                        ),
                        if (profile != null)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => context.push('/kyc'),
                            child: StatusPill(
                              label: profile.kycStatus.name == 'verified'
                                  ? 'KYC Verified'
                                  : 'KYC ${profile.kycStatus.name}',
                              color: profile.kycStatus.name == 'verified'
                                  ? UbtColors.accentDeep
                                  : UbtColors.warning,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/pay'),
                icon: const Icon(Icons.bolt_rounded, size: 18),
                label: const Text('Pay a bill'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (walletAsync.hasError)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ErrorRetryCard(
                message: 'Could not load wallet summary.',
                onRetry: () => ref.invalidate(walletProvider),
              ),
            ),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: UbtColors.brandGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: UbtColors.primary.withValues(alpha: 0.24),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Wallet balance',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.84),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'INR Account',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    UbtFormatters.money(wallet?.balance ?? 0),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => context.go('/wallet'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: UbtColors.primaryDeep,
                        minimumSize: const Size(0, 40),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add money'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/pay'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                        minimumSize: const Size(0, 40),
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Quick pay'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.sizeOf(context).width > 560 ? 3 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.28,
            children: [
              StatCard(
                label: 'Cashback earned',
                value: UbtFormatters.money(wallet?.cashbackBalance ?? 0),
                hint: '${UbtFormatters.money(monthCashback)} this month',
                icon: Icons.percent_rounded,
                tone: StatTone.accent,
              ),
              StatCard(
                label: 'Spent this month',
                value: UbtFormatters.money(monthSpend),
                hint: '${monthPayments.length} payment(s)',
                icon: Icons.trending_up_rounded,
              ),
              StatCard(
                label: 'Reward points',
                value: '${wallet?.rewardPoints ?? 0}',
                hint: '1 point per ₹100 paid',
                icon: Icons.auto_awesome_outlined,
              ),
            ],
          ),
          const SizedBox(height: 22),

          SectionHeader(
            title: 'Quick actions',
            subtitle: 'Jump straight into a category.',
            action: TextButton(
              onPressed: () => context.go('/pay'),
              child: const Text('All'),
            ),
          ),
          const SizedBox(height: 10),
          if (marketingAsync.isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else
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
                final c = categories[i];
                final isAcc = c.accent == 'accent';
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.go('/pay?category=${c.slug}'),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color:
                                  (isAcc ? UbtColors.accent : UbtColors.primary)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              categoryIconData(c.icon),
                              size: 20,
                              color: isAcc
                                  ? UbtColors.accentDeep
                                  : UbtColors.primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            c.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 22),

          // Saved billers
          SectionHeader(
            title: 'Saved billers',
            action: TextButton(
              onPressed: () => context.push('/billers'),
              child: const Text('Manage'),
            ),
          ),
          const SizedBox(height: 8),
          if (billers.isEmpty)
            const EmptyStateCard(
              icon: Icons.bookmark_outline,
              title: 'No saved billers yet',
              description:
                  'Save a biller while paying to repeat it in two taps.',
            )
          else
            for (final b in billers.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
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
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${b.providerName ?? ''} · ${b.consumerNumber}',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => context.push(
                        '/pay/${b.providerId}?consumer=${Uri.encodeComponent(b.consumerNumber)}',
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                      ),
                      child: const Text('Pay'),
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 20),

          // Upcoming reminders
          SectionHeader(
            title: 'Bill reminders',
            action: TextButton(
              onPressed: () => context.push('/reminders'),
              child: const Text('Schedule'),
            ),
          ),
          const SizedBox(height: 8),
          if (reminders.isEmpty)
            const EmptyStateCard(
              icon: Icons.alarm_outlined,
              title: 'No reminders scheduled',
              description: 'Add due-date reminders so you never miss a bill.',
            )
          else
            for (final r in reminders.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.calendar_month_outlined,
                      color: UbtColors.primary,
                    ),
                    title: Text(
                      r.nickname.isNotEmpty
                          ? r.nickname
                          : (r.providerName ?? 'Reminder'),
                    ),
                    subtitle: Text(
                      'Due day ${r.dueDay} · ${UbtFormatters.money(r.amount)}${r.isAutopay ? ' · Auto-pay' : ''}',
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 20),

          // Recent transactions
          SectionHeader(
            title: 'Recent transactions',
            action: TextButton(
              onPressed: () => context.go('/history'),
              child: const Text('View all'),
            ),
          ),
          const SizedBox(height: 8),
          if (payments.isEmpty)
            EmptyStateCard(
              icon: Icons.receipt_long_outlined,
              title: 'No transactions yet',
              description:
                  'Once you pay a bill it will appear here with its receipt.',
              action: FilledButton(
                onPressed: () => context.go('/pay'),
                child: const Text('Pay a bill'),
              ),
            )
          else
            for (final p in payments.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: UbtColors.primary.withValues(alpha: 0.1),
                      child: Icon(
                        categoryIconData(p.categoryIcon),
                        color: UbtColors.primary,
                      ),
                    ),
                    title: Text(
                      p.providerName ?? 'Biller',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(UbtFormatters.dateTime(p.createdAt)),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          UbtFormatters.money(p.amount),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (p.cashbackAmount > 0)
                          Text(
                            '+${UbtFormatters.money(p.cashbackAmount)} back',
                            style: const TextStyle(
                              fontSize: 11,
                              color: UbtColors.accentDeep,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    onTap: () => context.push('/transactions/${p.id}'),
                  ),
                ),
              ),

          // Offers strip
          if (offers.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionHeader(
              title: 'Offers for you',
              action: TextButton(
                onPressed: () => context.push('/offers'),
                child: const Text('All offers'),
              ),
            ),
            const SizedBox(height: 8),
            for (final o in offers.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      o.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(o.description),
                    trailing: StatusPill(
                      label: o.badge,
                      color: UbtColors.accentDeep,
                    ),
                  ),
                ),
              ),
          ],

          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: UbtColors.brandGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Refer a friend & earn rewards',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Share code ${profile?.referralCode ?? ''} and you both earn rewards.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.tonal(
                  onPressed: () => context.push('/referral'),
                  child: const Text('Invite'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
