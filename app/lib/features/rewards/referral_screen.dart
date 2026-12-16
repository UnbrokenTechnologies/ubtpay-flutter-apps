import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class ReferralScreen extends ConsumerWidget {
  const ReferralScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final referralsAsync = ref.watch(referralsProvider);
    final code = profile?.referralCode ?? '';
    final list = referralsAsync.valueOrNull ?? [];
    final earned = list.fold<double>(0, (s, r) => s + r.rewardAmount);

    return Scaffold(
      appBar: AppBar(title: const Text('Refer & Earn')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: UbtColors.brandGradient,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR REFERRAL CODE',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    code.isNotEmpty ? code : '—',
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: code.isEmpty
                            ? null
                            : () {
                                Clipboard.setData(ClipboardData(text: code));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Referral code copied'),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy code'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: code.isEmpty
                            ? null
                            : () => Share.share(
                                'Join UBT Pay and pay utility bills with instant cashback! Use my referral code: $code',
                              ),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Share invite'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Total earned: ${UbtFormatters.money(earned)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Your referrals'),
            const SizedBox(height: 8),
            if (list.isEmpty)
              const EmptyStateCard(
                icon: Icons.card_giftcard_outlined,
                title: 'No referrals yet',
                description:
                    'Share your code and your invites will be tracked here.',
              )
            else
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(
                        r.referredName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${r.status} · ${UbtFormatters.shortDate(r.createdAt)}',
                      ),
                      trailing: Text(
                        '+${UbtFormatters.money(r.rewardAmount)}',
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
    );
  }
}
