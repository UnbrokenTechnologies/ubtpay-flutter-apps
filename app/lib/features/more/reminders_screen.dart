import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  String? _categoryId;
  String? _providerId;
  final _consumerCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _nicknameCtrl = TextEditingController();
  int _dueDay = 5;
  int _leadDays = 3;
  bool _autopay = false;
  bool _saving = false;

  @override
  void dispose() {
    _consumerCtrl.dispose();
    _amountCtrl.dispose();
    _nicknameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (_categoryId == null || _providerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a category and biller')),
      );
      return;
    }
    if (_consumerCtrl.text.trim().isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter consumer number and valid amount')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(billPayRepositoryProvider)
          .createReminder(
            categoryId: _categoryId!,
            providerId: _providerId!,
            nickname: _nicknameCtrl.text.trim(),
            consumerNumber: _consumerCtrl.text.trim().toUpperCase(),
            amount: amount,
            dueDay: _dueDay,
            remindDaysBefore: _leadDays,
            isAutopay: _autopay,
          );
      final due = UbtFormatters.nextDueDate(_dueDay);
      final remindAt = due.subtract(Duration(days: _leadDays));
      await ref
          .read(localNotificationServiceProvider)
          .scheduleReminder(
            id: DateTime.now().millisecondsSinceEpoch % 100000,
            title: 'Bill due reminder',
            body:
                '${_nicknameCtrl.text.trim().isNotEmpty ? _nicknameCtrl.text.trim() : 'Utility bill'} (${UbtFormatters.money(amount)}) due on day $_dueDay.',
            scheduledAt: remindAt,
          );
      _consumerCtrl.clear();
      _amountCtrl.clear();
      _nicknameCtrl.clear();
      ref.invalidate(remindersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _autopay ? 'Reminder saved with auto-pay' : 'Reminder saved',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remindersAsync = ref.watch(remindersProvider);
    final categories =
        ref.watch(publicMarketingProvider).valueOrNull?.categories ?? [];
    final providersAsync = _categoryId != null
        ? ref.watch(providersByCategoryProvider(_categoryId!))
        : const AsyncValue<List<ProviderModel>>.data([]);

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders & Auto-pay')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Local Android due-date notifications are scheduled on your device. Automated server auto-pay runs via the backend process_bill_reminders cron job.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 16),

            const SectionHeader(title: 'Upcoming bills'),
            const SizedBox(height: 8),
            remindersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorRetryCard(
                message: 'Could not load reminders: $e',
                onRetry: () => ref.invalidate(remindersProvider),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return const EmptyStateCard(
                    icon: Icons.calendar_month_outlined,
                    title: 'No reminders yet',
                    description:
                        'Add a reminder below to get alerted before due dates.',
                  );
                }
                return Column(
                  children: [
                    for (final r in list) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      r.nickname.isNotEmpty
                                          ? r.nickname
                                          : (r.providerName ?? 'Reminder'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (r.isAutopay)
                                    const StatusPill(
                                      label: 'Auto-pay',
                                      color: UbtColors.primary,
                                    ),
                                  if (!r.isActive) ...[
                                    const SizedBox(width: 6),
                                    const StatusPill(
                                      label: 'Paused',
                                      color: UbtColors.warning,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${r.providerName ?? ''} · ${r.consumerNumber}',
                              ),
                              Builder(
                                builder: (_) {
                                  final due = UbtFormatters.nextDueDate(
                                    r.dueDay,
                                  );
                                  final days = UbtFormatters.daysUntil(due);
                                  return Text(
                                    '${UbtFormatters.money(r.amount)} due in $days day(s) (${UbtFormatters.shortDate(due)})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: days <= 2
                                          ? UbtColors.destructive
                                          : null,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  );
                                },
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  const Text(
                                    'Auto',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  Switch(
                                    value: r.isAutopay,
                                    onChanged: (v) async {
                                      await ref
                                          .read(billPayRepositoryProvider)
                                          .updateReminder(
                                            id: r.id,
                                            isAutopay: v,
                                          );
                                      ref.invalidate(remindersProvider);
                                    },
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      await ref
                                          .read(billPayRepositoryProvider)
                                          .updateReminder(
                                            id: r.id,
                                            isActive: !r.isActive,
                                          );
                                      ref.invalidate(remindersProvider);
                                    },
                                    child: Text(
                                      r.isActive ? 'Pause' : 'Resume',
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: UbtColors.destructive,
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(billPayRepositoryProvider)
                                          .deleteReminder(r.id);
                                      ref.invalidate(remindersProvider);
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'New reminder',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _categoryId,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final c in categories)
                          DropdownMenuItem(value: c.id, child: Text(c.name)),
                      ],
                      onChanged: (v) => setState(() {
                        _categoryId = v;
                        _providerId = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _providerId,
                      decoration: const InputDecoration(labelText: 'Biller'),
                      items: [
                        for (final p in providersAsync.valueOrNull ?? [])
                          DropdownMenuItem(value: p.id, child: Text(p.name)),
                      ],
                      onChanged: (v) => setState(() => _providerId = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _consumerCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Consumer number',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Amount (₹)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: _dueDay,
                            decoration: const InputDecoration(
                              labelText: 'Due day',
                            ),
                            items: [
                              for (var d = 1; d <= 28; d++)
                                DropdownMenuItem(value: d, child: Text('$d')),
                            ],
                            onChanged: (v) => setState(() => _dueDay = v ?? 5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: _leadDays,
                      decoration: const InputDecoration(labelText: 'Remind me'),
                      items: const [0, 1, 2, 3, 5, 7, 10]
                          .map(
                            (d) => DropdownMenuItem(
                              value: d,
                              child: Text(
                                d == 0 ? 'On due date' : '$d day(s) before',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _leadDays = v ?? 3),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nicknameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nickname (optional)',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _autopay,
                      onChanged: (v) => setState(() => _autopay = v),
                      title: const Text('Auto-pay this bill'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: const Text('Save reminder'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
