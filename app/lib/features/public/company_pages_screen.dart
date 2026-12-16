import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final company = ref.watch(publicMarketingProvider).valueOrNull?.company;
    final name = company?.companyName ?? 'UBT Pay';
    return Scaffold(
      appBar: AppBar(title: Text('About $name')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'One secure account for every household bill in India',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 10),
            Text(
              '$name is a consumer bill payment platform bringing electricity, water, gas, broadband, mobile recharge, DTH, FASTag and more into a single wallet — with instant cashback, saved billers and downloadable PDF receipts.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            const _InfoCard(
              icon: Icons.verified_user_outlined,
              title: 'Security first',
              body:
                  'TLS transport, row-level database isolation, private KYC document storage and verified payment gateway settlement.',
            ),
            const _InfoCard(
              icon: Icons.track_changes_outlined,
              title: 'Honest pricing',
              body:
                  'Wallet-funded bill payments carry no convenience fee. Cashback rules are published upfront before you pay.',
            ),
            const _InfoCard(
              icon: Icons.rocket_launch_outlined,
              title: 'Speed that shows',
              body:
                  'Saved billers, due-date reminders and one-tap repeat payments make monthly bills effortless.',
            ),
            const _InfoCard(
              icon: Icons.headset_mic_outlined,
              title: 'Real support',
              body:
                  'In-app support ticketing with conversation threads plus email and WhatsApp grievance help.',
            ),
          ],
        ),
      ),
    );
  }
}

class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marketing = ref.watch(publicMarketingProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Contact & Support')),
      body: SafeArea(
        child: marketing.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: ErrorRetryCard(
              message: 'Could not load contact details: $e',
              onRetry: () => ref.invalidate(publicMarketingProvider),
            ),
          ),
          data: (bundle) {
            final s = bundle.company;
            final digits = s.whatsappNumber.replaceAll(RegExp(r'\D'), '');
            final waDigits = digits.length == 10 ? '91$digits' : digits;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Talk to ${s.companyName} customer support',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.mail_outline),
                        title: const Text('Email support'),
                        subtitle: Text(s.supportEmail),
                        onTap: () =>
                            launchUrl(Uri.parse('mailto:${s.supportEmail}')),
                      ),
                      if (s.supportPhone.isNotEmpty)
                        ListTile(
                          leading: const Icon(Icons.phone_outlined),
                          title: const Text(
                            'Phone support (Mon–Sat, 9:30 AM – 7:00 PM IST)',
                          ),
                          subtitle: Text(s.supportPhone),
                          onTap: () => launchUrl(
                            Uri.parse(
                              'tel:${s.supportPhone.replaceAll(' ', '')}',
                            ),
                          ),
                        ),
                      if (waDigits.isNotEmpty)
                        ListTile(
                          leading: const Icon(Icons.chat_outlined),
                          title: const Text('WhatsApp'),
                          subtitle: Text(s.whatsappNumber),
                          onTap: () => launchUrl(
                            Uri.parse('https://wa.me/$waDigits'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: const Text('Registered office'),
                        subtitle: Text(
                          s.fullAddress.isNotEmpty
                              ? s.fullAddress
                              : 'Address available on request.',
                        ),
                      ),
                      if (s.gstin.isNotEmpty)
                        ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: const Text('GSTIN'),
                          subtitle: Text(s.gstin),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const _InfoCard(
                  icon: Icons.gavel_outlined,
                  title: 'Grievance redressal',
                  body:
                      'Tickets are acknowledged within 24 working hours. If unresolved beyond 7 working days, escalate with "Grievance escalation" and your ticket number in the email subject.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class LegalPageScreen extends StatelessWidget {
  const LegalPageScreen({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final (title, sections) = _contentFor(kind);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final sec in sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sec.$1,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          sec.$2,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  (String, List<(String, String)>) _contentFor(String kind) {
    switch (kind) {
      case 'privacy':
        return (
          'Privacy Policy',
          const [
            (
              '1. Information we collect',
              'Account data (name, mobile number, email, password hash), KYC identity documents stored privately, transaction details and security activity logs.',
            ),
            (
              '2. How we use your data',
              'Used solely to process bill payments, verify KYC, credit cashback/rewards, send transaction alerts and prevent fraud. We never sell personal data.',
            ),
            (
              '3. Payment & card data',
              'Card, UPI and netbanking details are processed by our PCI-DSS compliant gateway partner. UBT Pay never stores card numbers, CVVs or UPI PINs.',
            ),
            (
              '4. Security & retention',
              'TLS encryption in transit, row-level security isolation per user and short-lived signed URLs for KYC documents.',
            ),
          ],
        );
      case 'refund':
        return (
          'Refund & Cancellation Policy',
          const [
            (
              '1. Successful payments',
              'Confirmed bill payments cannot be cancelled. Adjustments after biller credit must be sought from the biller with your receipt.',
            ),
            (
              '2. Failed or rejected payments',
              'Debited payments rejected by the biller auto-reverse to your UBT Pay wallet, usually within 24 hours. Linked cashback is reversed simultaneously.',
            ),
            (
              '3. Wallet top-ups',
              'Top-ups debited by your bank but not credited are reconciled and refunded to the original method within 5–7 working days.',
            ),
            (
              '4. Raising disputes',
              'Raise a support ticket within 30 days with your transaction reference.',
            ),
          ],
        );
      case 'cookies':
        return (
          'Cookie & Storage Policy',
          const [
            (
              '1. Session & secure storage',
              'On Android, authentication tokens are stored in EncryptedSharedPreferences via flutter_secure_storage. Passwords are never stored locally.',
            ),
            (
              '2. Preferences',
              'Theme choice (light/dark) and "Remember me" preferences are saved locally on your device.',
            ),
            (
              '3. Third-party checkout',
              'Razorpay checkout uses its own secure session context governed by Razorpay privacy policies.',
            ),
          ],
        );
      case 'disclaimer':
        return (
          'Disclaimer',
          const [
            (
              '1. Payment facilitation only',
              'UBT Pay transmits payment instructions to billers and aggregators and does not supply electricity, water, gas or telecom services.',
            ),
            (
              '2. Biller accuracy',
              'Always verify your consumer number before confirming. We are not liable for biller tariff errors or third-party outages.',
            ),
            (
              '3. Promotional rewards',
              'Cashback, coupons, check-in points, spin rewards and referrals are promotional and subject to published limits.',
            ),
          ],
        );
      default:
        return (
          'Terms and Conditions',
          const [
            (
              '1. Eligibility',
              'You must be 18+ and resident in India. Keep your account credentials confidential.',
            ),
            (
              '2. Wallet & KYC',
              'Wallet-funded bill payments require verified KYC status. Balances do not earn interest and are non-transferable.',
            ),
            (
              '3. Cashback & referrals',
              'Reward points convert at 10 points = ₹1 wallet cashback unless updated in reward settings. Referral rewards credit after KYC and first successful payment.',
            ),
            ('4. Governing law', 'Governed by the laws of India.'),
          ],
        );
    }
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(body, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
