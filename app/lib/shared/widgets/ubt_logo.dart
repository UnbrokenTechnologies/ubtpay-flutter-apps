import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/app_providers.dart';

class UbtLogo extends ConsumerWidget {
  const UbtLogo({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marketing = ref.watch(publicMarketingProvider).valueOrNull;
    final name = marketing?.company.companyName ?? 'UBT Pay';
    final spaceAt = name.indexOf(' ');
    final head = spaceAt > 0 ? name.substring(0, spaceAt) : name;
    final tail = spaceAt > 0 ? name.substring(spaceAt) : '';

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/logo.png',
              width: compact ? 30 : 34,
              height: compact ? 30 : 34,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: compact ? 30 : 34,
                height: compact ? 30 : 34,
                decoration: BoxDecoration(
                  gradient: UbtColors.brandGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text.rich(
            TextSpan(
              text: head,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: compact ? 16 : 18,
              ),
              children: [
                TextSpan(
                  text: tail,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
