import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _subjectCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  String _category = 'payment';
  bool _creating = false;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subjectCtrl.text.trim().length < 4 ||
        _msgCtrl.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a subject (4+ chars) and message (10+ chars)'),
        ),
      );
      return;
    }
    setState(() => _creating = true);
    try {
      await ref
          .read(billPayRepositoryProvider)
          .createSupportTicket(
            subject: _subjectCtrl.text,
            category: _category,
            message: _msgCtrl.text,
          );
      _subjectCtrl.clear();
      _msgCtrl.clear();
      ref.invalidate(supportTicketsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Ticket raised. We'll get back to you shortly."),
        ),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticketsAsync = ref.watch(supportTicketsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Support')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Raise a ticket',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _subjectCtrl,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'Subject',
                        hintText: 'Payment not reflecting',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: const [
                        DropdownMenuItem(
                          value: 'payment',
                          child: Text('Payment'),
                        ),
                        DropdownMenuItem(
                          value: 'wallet',
                          child: Text('Wallet'),
                        ),
                        DropdownMenuItem(
                          value: 'cashback',
                          child: Text('Cashback'),
                        ),
                        DropdownMenuItem(
                          value: 'account',
                          child: Text('Account'),
                        ),
                        DropdownMenuItem(value: 'other', child: Text('Other')),
                      ],
                      onChanged: (v) =>
                          setState(() => _category = v ?? 'payment'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _msgCtrl,
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        labelText: 'Describe the issue',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _creating ? null : _submit,
                      child: const Text('Submit ticket'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Your tickets'),
            const SizedBox(height: 8),
            ticketsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorRetryCard(
                message: 'Could not load tickets: $e',
                onRetry: () => ref.invalidate(supportTicketsProvider),
              ),
              data: (tickets) {
                if (tickets.isEmpty) {
                  return const EmptyStateCard(
                    icon: Icons.headset_mic_outlined,
                    title: 'No tickets yet',
                  );
                }
                return Column(
                  children: [
                    for (final t in tickets)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              t.subject,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${t.ticketNumber} · ${UbtFormatters.shortDate(t.createdAt)}',
                            ),
                            trailing: StatusPill(
                              label: t.status.value,
                              color: UbtColors.primary,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _TicketThreadScreen(ticket: t),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketThreadScreen extends ConsumerStatefulWidget {
  const _TicketThreadScreen({required this.ticket});
  final SupportTicketModel ticket;

  @override
  ConsumerState<_TicketThreadScreen> createState() =>
      _TicketThreadScreenState();
}

class _TicketThreadScreenState extends ConsumerState<_TicketThreadScreen> {
  final _replyCtrl = TextEditingController();
  bool _sending = false;
  late Future<List<SupportMessageModel>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = ref
        .read(billPayRepositoryProvider)
        .loadTicketMessages(widget.ticket.id);
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.ticket.ticketNumber)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: FutureBuilder<List<SupportMessageModel>>(
                future: _future,
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final msgs = snap.data!;
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: msgs.length,
                    itemBuilder: (_, i) {
                      final m = msgs[i];
                      final isSupport = m.sender == 'support';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSupport
                              ? UbtColors.primary.withValues(alpha: 0.1)
                              : Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: UbtColors.borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.sender.toUpperCase()} · ${UbtFormatters.dateTime(m.createdAt)}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(m.message),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Write a reply…',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _sending
                        ? null
                        : () async {
                            final text = _replyCtrl.text.trim();
                            if (text.isEmpty) return;
                            setState(() => _sending = true);
                            try {
                              await ref
                                  .read(billPayRepositoryProvider)
                                  .replySupportTicket(
                                    ticketId: widget.ticket.id,
                                    message: text,
                                  );
                              _replyCtrl.clear();
                              setState(_reload);
                            } finally {
                              if (mounted) setState(() => _sending = false);
                            }
                          },
                    child: const Text('Send'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
