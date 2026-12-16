import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class RewardsScreen extends ConsumerStatefulWidget {
  const RewardsScreen({super.key});

  @override
  ConsumerState<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends ConsumerState<RewardsScreen>
    with SingleTickerProviderStateMixin {
  final _redeemCtrl = TextEditingController();
  late final AnimationController _spinCtrl;
  Animation<double>? _spinAnim;
  double _wheelTurns = 0;
  bool _spinning = false;
  bool _redeeming = false;
  bool _checkingIn = false;
  String? _lastWin;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    _redeemCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAdGateAndCheckin(
    AdCampaignModel? campaign,
    int points,
  ) async {
    final watched = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AdGateDialog(campaign: campaign, points: points),
    );
    if (watched != true) return;
    setState(() => _checkingIn = true);
    try {
      final row = await ref
          .read(rewardsRepositoryProvider)
          .performDailyCheckin(campaignId: campaign?.id);
      ref.invalidate(dailyCheckinsProvider);
      ref.invalidate(walletProvider);
      ref.invalidate(notificationsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Day ${row.streakDay} check-in — +${row.pointsAwarded} points',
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
      if (mounted) setState(() => _checkingIn = false);
    }
  }

  Future<void> _spin(List<SpinSegmentModel> segments) async {
    if (_spinning || segments.isEmpty) return;
    setState(() {
      _spinning = true;
      _lastWin = null;
    });
    try {
      final result = await ref
          .read(rewardsRepositoryProvider)
          .performSpinWheel();
      final idx = max(0, segments.indexWhere((s) => s.id == result.segmentId));
      final step = 1.0 / segments.length;
      final targetTurns = _wheelTurns + 5.0 + (1.0 - (idx * step + step / 2));
      _spinAnim = Tween<double>(
        begin: _wheelTurns,
        end: targetTurns,
      ).animate(CurvedAnimation(parent: _spinCtrl, curve: Curves.easeOutCubic));
      _spinCtrl.reset();
      await _spinCtrl.forward();
      _wheelTurns = targetTurns;

      ref.invalidate(spinResultsProvider);
      ref.invalidate(walletProvider);
      ref.invalidate(notificationsProvider);

      if (!mounted) return;
      setState(() => _lastWin = result.segmentLabel);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.pointsAwarded > 0
                ? 'You won ${result.pointsAwarded} points!'
                : '${result.segmentLabel} — come back tomorrow.',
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
      if (mounted) setState(() => _spinning = false);
    }
  }

  Future<void> _redeem(int rate) async {
    final pts = int.tryParse(_redeemCtrl.text.trim()) ?? 0;
    if (pts <= 0 || _redeeming) return;
    setState(() => _redeeming = true);
    try {
      await ref.read(rewardsRepositoryProvider).redeemPoints(pts);
      _redeemCtrl.clear();
      ref.invalidate(walletProvider);
      ref.invalidate(cashbackTxnsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${UbtFormatters.money(pts / rate)} cashback added to your wallet',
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
      if (mounted) setState(() => _redeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider).valueOrNull;
    final checkinRewards = ref.watch(checkinRewardsProvider).valueOrNull ?? [];
    final segments = ref.watch(spinSegmentsProvider).valueOrNull ?? [];
    final settings =
        ref.watch(rewardSettingsProvider).valueOrNull ??
        const RewardSettingsModel(pointsPerRupee: 10, minRedeemPoints: 100);
    final checkins = ref.watch(dailyCheckinsProvider).valueOrNull ?? [];
    final spins = ref.watch(spinResultsProvider).valueOrNull ?? [];
    final campaigns = ref.watch(adCampaignsProvider).valueOrNull ?? [];
    final adCampaign = campaigns.firstOrNull;

    final today = DateTime.now().toIso8601String().substring(0, 10);
    final checkedInToday = checkins.any((c) => c.checkinDate == today);
    final spunToday = spins.any((s) => s.spinDate == today);
    final lastCheckin = checkins.firstOrNull;
    final streakDay = lastCheckin != null && lastCheckin.checkinDate == today
        ? lastCheckin.streakDay
        : 0;
    final nextDay = streakDay >= 7 || streakDay == 0 ? 1 : streakDay + 1;
    final streakDayPts =
        checkinRewards
            .where((r) => r.dayIndex == nextDay)
            .firstOrNull
            ?.points ??
        10;
    final checkinPts = (adCampaign?.pointsOverride ?? 0) > 0
        ? adCampaign!.pointsOverride!
        : streakDayPts;

    final points = wallet?.rewardPoints ?? 0;
    final rate = settings.pointsPerRupee;
    final minRedeem = settings.minRedeemPoints;

    return Scaffold(
      appBar: AppBar(title: const Text('Rewards & Spin')),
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
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'REWARD POINTS',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$points',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(fontSize: 28),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'WORTH',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                UbtFormatters.money(points / rate),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontSize: 24,
                                      color: UbtColors.accentDeep,
                                    ),
                              ),
                              Text(
                                '$rate points = ₹1',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _redeemCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              hintText: 'Min $minRedeem',
                              helperText: 'Multiples of $rate points',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: (_redeeming || points < minRedeem)
                              ? null
                              : () => _redeem(rate),
                          child: const Text('Redeem'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Daily check-in
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Daily check-in',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (streakDay > 0)
                          StatusPill(
                            label: 'Streak day $streakDay',
                            color: UbtColors.accentDeep,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in checkinRewards)
                          Container(
                            width: 68,
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: streakDay >= r.dayIndex
                                  ? UbtColors.accent.withValues(alpha: 0.14)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: streakDay >= r.dayIndex
                                    ? UbtColors.accent
                                    : UbtColors.borderLight,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'DAY ${r.dayIndex}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '+${r.points}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: (checkedInToday || _checkingIn)
                          ? null
                          : () => _openAdGateAndCheckin(adCampaign, checkinPts),
                      child: Text(
                        checkedInToday
                            ? 'Checked in today'
                            : 'Watch ad & earn $checkinPts points',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Spin the wheel
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Spin the wheel',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (segments.isNotEmpty)
                      SizedBox(
                        width: 240,
                        height: 254,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              top: 0,
                              child: Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 38,
                                color: UbtColors.warning,
                              ),
                            ),
                            Positioned(
                              top: 20,
                              child: AnimatedBuilder(
                                animation: _spinCtrl,
                                builder: (_, _) {
                                  final turns = _spinAnim?.value ?? _wheelTurns;
                                  return Transform.rotate(
                                    angle: turns * 2 * pi,
                                    child: CustomPaint(
                                      size: const Size(220, 220),
                                      painter: _WheelPainter(segments),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Container(
                              width: 58,
                              height: 58,
                              margin: const EdgeInsets.only(top: 14),
                              decoration: const BoxDecoration(
                                color: Color(0xFF1E2A5A),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'SPIN',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_lastWin != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Result: $_lastWin',
                        style: const TextStyle(
                          color: UbtColors.accentDeep,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: (spunToday || _spinning || segments.isEmpty)
                            ? null
                            : () => _spin(segments),
                        child: Text(
                          spunToday
                              ? 'Come back tomorrow'
                              : _spinning
                              ? 'Spinning...'
                              : 'Spin now — 1 free spin daily',
                        ),
                      ),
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

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.segments);
  final List<SpinSegmentModel> segments;

  static const _palette = [
    Color(0xFFF5167E),
    Color(0xFF00A3FF),
    Color(0xFF9B1FE8),
    Color(0xFFFFC400),
    Color(0xFFFF7A00),
    Color(0xFF00B84D),
    Color(0xFFFF2D2D),
    Color(0xFF00C8C8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final step = (2 * pi) / segments.length;

    for (var i = 0; i < segments.length; i++) {
      final start = -pi / 2 + i * step;
      final paint = Paint()..color = _palette[i % _palette.length];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        step,
        true,
        paint,
      );

      final border = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        step,
        true,
        border,
      );

      final mid = start + step / 2;
      final label = segments[i].points > 0
          ? '${segments[i].points} pts'
          : '0 pts';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = Offset(
        center.dx + cos(mid) * radius * 0.64 - tp.width / 2,
        center.dy + sin(mid) * radius * 0.64 - tp.height / 2,
      );
      tp.paint(canvas, pos);
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) =>
      oldDelegate.segments != segments;
}

class _AdGateDialog extends StatefulWidget {
  const _AdGateDialog({required this.campaign, required this.points});
  final AdCampaignModel? campaign;
  final int points;

  @override
  State<_AdGateDialog> createState() => _AdGateDialogState();
}

class _AdGateDialogState extends State<_AdGateDialog> {
  late int _left;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _left = widget.campaign?.watchSeconds ?? 5;
    if (widget.campaign?.isConfigured ?? false) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _left <= 0) {
          t.cancel();
          return;
        }
        setState(() => _left -= 1);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final configured = c?.isConfigured ?? false;
    final done = _left == 0;

    return AlertDialog(
      title: Text('Watch ad to earn ${widget.points} pts'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.play_circle_outline_rounded,
                  size: 42,
                  color: UbtColors.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  configured
                      ? (c?.name ?? 'Sponsored message')
                      : 'No active ad campaign configured',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  configured
                      ? (done
                            ? 'Ad finished — claim your points.'
                            : 'Reward unlocks in ${_left}s')
                      : 'No active ad campaign is configured right now.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (c?.clickUrl != null && c!.clickUrl!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse(c.clickUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Learn more'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (!configured || done)
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
        FilledButton(
          onPressed: (configured && done)
              ? () => Navigator.of(context).pop(true)
              : null,
          child: Text(
            !configured
                ? 'Ad unavailable'
                : done
                ? 'Claim ${widget.points} points'
                : 'Please wait ${_left}s',
          ),
        ),
      ],
    );
  }
}
