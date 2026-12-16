import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/location/security_location_service.dart';
import '../../core/notifications/local_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().length < 2) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(billPayRepositoryProvider)
          .updateProfile(
            fullName: _nameCtrl.text,
            addressLine: _addrCtrl.text,
            city: _cityCtrl.text,
            state: _stateCtrl.text,
            pincode: _pinCtrl.text,
          );
      ref.invalidate(profileProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated')));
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
    final profile = ref.watch(profileProvider).valueOrNull;
    if (profile != null && !_hydrated) {
      _hydrated = true;
      _nameCtrl.text = profile.fullName;
      _addrCtrl.text = profile.addressLine ?? '';
      _cityCtrl.text = profile.city ?? '';
      _stateCtrl.text = profile.state ?? '';
      _pinCtrl.text = profile.pincode ?? '';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profile != null)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(profile.mobileNumber)),
                  if (profile.email != null) Chip(label: Text(profile.email!)),
                  ActionChip(
                    label: Text('KYC: ${profile.kycStatus.label}'),
                    onPressed: () => context.push('/kyc'),
                  ),
                ],
              ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Full name'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addrCtrl,
                      decoration: const InputDecoration(labelText: 'Address'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _cityCtrl,
                      decoration: const InputDecoration(labelText: 'City'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _stateCtrl,
                      decoration: const InputDecoration(labelText: 'State'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pinCtrl,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'PIN code',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: const Text('Save changes'),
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

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  UserSettingsModel? _draft;
  AndroidNotificationPermission _perm = AndroidNotificationPermission.denied;
  LocationPermissionState _locPerm = LocationPermissionState.denied;
  bool _saving = false;
  bool _verifyingLocation = false;

  @override
  void initState() {
    super.initState();
    _checkPerm();
  }

  Future<void> _checkPerm() async {
    final p = await ref
        .read(localNotificationServiceProvider)
        .checkPermission();
    final l = await ref.read(securityLocationServiceProvider).checkPermission();
    if (mounted) {
      setState(() {
        _perm = p;
        _locPerm = l;
      });
    }
  }

  Future<void> _verifySecurityLocation() async {
    if (_locPerm == LocationPermissionState.permanentlyDenied) {
      await ref.read(securityLocationServiceProvider).openLocationSettings();
      await _checkPerm();
      return;
    }
    setState(() => _verifyingLocation = true);
    try {
      final messenger = ScaffoldMessenger.of(context);
      final snap = await ref
          .read(securityLocationTrackerProvider)
          .captureAndStore(
            event: 'security_location',
            force: true,
            requestPermission: true,
          );
      await _checkPerm();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            snap != null
                ? 'Security location updated (${snap.locality ?? '${snap.latitude.toStringAsFixed(4)}, ${snap.longitude.toStringAsFixed(4)}'})'
                : 'Location permission or GPS fix is required for security logging.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _verifyingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(settingsProvider).valueOrNull;
    final logs = ref.watch(activityLogsProvider).valueOrNull ?? [];
    final themeMode = ref.watch(themeModeProvider);
    final current = _draft ?? remote;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Activity')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('System'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (s) =>
                          ref.read(themeModeProvider.notifier).setMode(s.first),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            Card(
              child: ListTile(
                title: const Text(
                  'Android notifications',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _perm == AndroidNotificationPermission.granted
                      ? 'Device alerts enabled'
                      : _perm == AndroidNotificationPermission.permanentlyDenied
                      ? 'Blocked in Android Settings — re-enable there'
                      : 'Allow device alerts for bills and payments',
                ),
                trailing: OutlinedButton(
                  onPressed: _perm == AndroidNotificationPermission.granted
                      ? null
                      : () async {
                          final next = await ref
                              .read(localNotificationServiceProvider)
                              .requestPermission();
                          if (mounted) setState(() => _perm = next);
                        },
                  child: Text(
                    _perm == AndroidNotificationPermission.granted
                        ? 'Enabled'
                        : 'Allow',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            Card(
              child: ListTile(
                leading: Icon(
                  _locPerm == LocationPermissionState.granted
                      ? Icons.my_location_rounded
                      : Icons.location_off_outlined,
                  color: _locPerm == LocationPermissionState.granted
                      ? UbtColors.accentDeep
                      : UbtColors.warning,
                ),
                title: const Text(
                  'Security location check',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _locPerm == LocationPermissionState.granted
                      ? 'Active — device location is recorded in security logs'
                      : _locPerm == LocationPermissionState.permanentlyDenied
                      ? 'Blocked in Android Settings — allow location for account security'
                      : 'Allow location access to secure login & payment sessions',
                ),
                trailing: OutlinedButton(
                  onPressed: _verifyingLocation
                      ? null
                      : _verifySecurityLocation,
                  child: _verifyingLocation
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _locPerm == LocationPermissionState.granted
                              ? 'Update'
                              : _locPerm ==
                                    LocationPermissionState.permanentlyDenied
                              ? 'Settings'
                              : 'Allow',
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            if (current != null)
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: current.inappEnabled,
                      onChanged: (v) => setState(
                        () => _draft = current.copyWith(inappEnabled: v),
                      ),
                      title: const Text('In-app notifications'),
                    ),
                    SwitchListTile(
                      value: current.emailEnabled,
                      onChanged: (v) => setState(
                        () => _draft = current.copyWith(emailEnabled: v),
                      ),
                      title: const Text('Email notifications'),
                    ),
                    SwitchListTile(
                      value: current.pushEnabled,
                      onChanged: (v) => setState(
                        () => _draft = current.copyWith(pushEnabled: v),
                      ),
                      title: const Text('Push notifications'),
                    ),
                    SwitchListTile(
                      value: current.marketingEnabled,
                      onChanged: (v) => setState(
                        () => _draft = current.copyWith(marketingEnabled: v),
                      ),
                      title: const Text('Offers & promotions'),
                    ),
                    SwitchListTile(
                      value: current.profileVisible,
                      onChanged: (v) => setState(
                        () => _draft = current.copyWith(profileVisible: v),
                      ),
                      title: const Text('Profile visibility on referrals'),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _saving
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  setState(() => _saving = true);
                                  try {
                                    await ref
                                        .read(billPayRepositoryProvider)
                                        .updateSettings(current);
                                    ref.invalidate(settingsProvider);
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          content: Text('Settings saved'),
                                        ),
                                      );
                                    }
                                  } finally {
                                    if (mounted) {
                                      setState(() => _saving = false);
                                    }
                                  }
                                },
                          child: const Text('Save settings'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),

            Text(
              'Recent activity logs',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (logs.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No recent activity logged yet.'),
                ),
              )
            else
              for (final log in logs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Card(
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        log.action.contains('location')
                            ? Icons.my_location_rounded
                            : Icons.history_rounded,
                        color: log.action.contains('location')
                            ? UbtColors.accentDeep
                            : UbtColors.primary,
                      ),
                      title: Text(
                        log.action,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        log.device.isNotEmpty
                            ? '${log.detail}\n${log.device} · ${UbtFormatters.dateTime(log.createdAt)}'
                            : '${log.detail} · ${UbtFormatters.dateTime(log.createdAt)}',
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
