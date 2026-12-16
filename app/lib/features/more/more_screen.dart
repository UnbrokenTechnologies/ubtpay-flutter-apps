import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: UbtColors.primary.withValues(alpha: 0.14),
                  child: Text(
                    UbtFormatters.initials(profile?.fullName),
                    style: const TextStyle(
                      color: UbtColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile?.fullName.isNotEmpty == true
                            ? profile!.fullName
                            : 'Your account',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile?.mobileNumber.isNotEmpty == true
                            ? '+91 ${profile!.mobileNumber}'
                            : '',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (profile != null) ...[
                        const SizedBox(height: 6),
                        StatusPill(
                          label: profile.kycStatus.name == 'verified'
                              ? 'KYC Verified'
                              : 'KYC ${profile.kycStatus.name}',
                          color: profile.kycStatus.name == 'verified'
                              ? UbtColors.accentDeep
                              : UbtColors.warning,
                        ),
                      ],
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/profile'),
                  child: const Text('Edit'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Rewards & Utilities'),
        const SizedBox(height: 8),

        Card(
          child: Column(
            children: [
              _NavTile(
                Icons.auto_awesome_outlined,
                'Rewards & Spin',
                '/rewards',
              ),
              _NavTile(Icons.percent_rounded, 'Cashback', '/cashback'),
              _NavTile(
                Icons.local_offer_outlined,
                'Offers & Coupons',
                '/offers',
              ),
              _NavTile(
                Icons.card_giftcard_outlined,
                'Refer & Earn',
                '/referral',
              ),
              _NavTile(Icons.bookmark_outline, 'Saved Billers', '/billers'),
              _NavTile(
                Icons.alarm_outlined,
                'Reminders & Auto-pay',
                '/reminders',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Account & Security'),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              _NavTile(
                Icons.notifications_outlined,
                'Notifications',
                '/notifications',
              ),
              _NavTile(
                Icons.verified_user_outlined,
                'KYC Verification',
                '/kyc',
              ),
              _NavTile(Icons.headset_mic_outlined, 'Support', '/support'),
              _NavTile(
                Icons.settings_outlined,
                'Settings & Activity Logs',
                '/settings',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Company & Policies'),
        const SizedBox(height: 8),

        Card(
          child: Column(
            children: [
              _NavTile(Icons.apps_outlined, 'Services Directory', '/services'),
              _NavTile(Icons.info_outline, 'About UBT Pay', '/about'),
              _NavTile(
                Icons.contact_support_outlined,
                'Contact Us',
                '/contact',
              ),
              _NavTile(
                Icons.privacy_tip_outlined,
                'Privacy Policy',
                '/privacy-policy',
              ),
              _NavTile(
                Icons.description_outlined,
                'Terms & Conditions',
                '/terms-and-conditions',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        OutlinedButton.icon(
          onPressed: () async {
            await ref.read(authControllerProvider.notifier).signOut();
            if (context.mounted) context.go('/auth?mode=login');
          },
          icon: const Icon(Icons.logout_rounded, color: UbtColors.destructive),
          label: const Text(
            'Log out',
            style: TextStyle(color: UbtColors.destructive),
          ),
        ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile(this.icon, this.title, this.route);
  final IconData icon;
  final String title;
  final String route;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push(route),
    );
  }
}
