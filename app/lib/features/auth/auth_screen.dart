import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/app_providers.dart';
import '../../data/repositories/repositories.dart';
import '../../shared/widgets/ubt_logo.dart';

enum AuthMode { login, register, forgot }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialMode = AuthMode.login});

  final AuthMode initialMode;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  late AuthMode _mode;
  String? _prefillLogin;
  String? _verifiedBannerEmail;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void didUpdateWidget(covariant AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialMode != widget.initialMode) {
      _mode = widget.initialMode;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: canPop
            ? BackButton(onPressed: () => Navigator.of(context).maybePop())
            : null,
        title: const UbtLogo(compact: true),
        actions: [
          IconButton(
            tooltip: 'Toggle theme',
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF0E1B3A), UbtColors.bgDark, UbtColors.bgDark]
                : const [
                    Color(0xFFE9F0FF),
                    UbtColors.bgLight,
                    UbtColors.bgLight,
                  ],
            stops: const [0.0, 0.34, 1.0],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? UbtColors.surfaceDark.withValues(alpha: 0.85)
                            : Colors.white.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? UbtColors.borderDark
                              : UbtColors.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.verified_user_outlined,
                              size: 16,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Enterprise Utility & Wallet Portal',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: const Color(
                                    0xFF0F172A,
                                  ).withValues(alpha: 0.06),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                      ),
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: BorderSide(
                            color: isDark
                                ? UbtColors.borderDark
                                : UbtColors.borderLight,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: _mode == AuthMode.forgot
                              ? _ForgotForm(
                                  onBack: () =>
                                      setState(() => _mode = AuthMode.login),
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SegmentedButton<AuthMode>(
                                      segments: const [
                                        ButtonSegment(
                                          value: AuthMode.login,
                                          label: Text('Sign in'),
                                        ),
                                        ButtonSegment(
                                          value: AuthMode.register,
                                          label: Text('Create account'),
                                        ),
                                      ],
                                      selected: {_mode},
                                      onSelectionChanged: (s) => setState(() {
                                        _mode = s.first;
                                        if (_mode == AuthMode.register) {
                                          _verifiedBannerEmail = null;
                                        }
                                      }),
                                    ),
                                    const SizedBox(height: 20),
                                    if (_mode == AuthMode.login)
                                      _LoginForm(
                                        initialIdentifier: _prefillLogin,
                                        verifiedEmail: _verifiedBannerEmail,
                                        onForgot: () => setState(
                                          () => _mode = AuthMode.forgot,
                                        ),
                                      )
                                    else
                                      _RegisterForm(
                                        onVerified: (email) => setState(() {
                                          _prefillLogin = email;
                                          _verifiedBannerEmail = email;
                                          _mode = AuthMode.login;
                                        }),
                                        onSwitchToLogin: (identifier) =>
                                            setState(() {
                                              _prefillLogin = identifier;
                                              _verifiedBannerEmail = null;
                                              _mode = AuthMode.login;
                                            }),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 4,
                      children: [
                        TextButton(
                          onPressed: () => context.push('/services'),
                          child: const Text('Services'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/offers'),
                          child: const Text('Offers'),
                        ),
                        TextButton(
                          onPressed: () => context.push('/privacy-policy'),
                          child: const Text('Privacy'),
                        ),
                        TextButton(
                          onPressed: () =>
                              context.push('/terms-and-conditions'),
                          child: const Text('Terms'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginForm extends ConsumerStatefulWidget {
  const _LoginForm({
    required this.onForgot,
    this.initialIdentifier,
    this.verifiedEmail,
  });
  final VoidCallback onForgot;
  final String? initialIdentifier;
  final String? verifiedEmail;

  @override
  ConsumerState<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _mobileCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _remember = true;
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialIdentifier != null &&
        widget.initialIdentifier!.isNotEmpty) {
      _mobileCtrl.text = widget.initialIdentifier!;
    }
  }

  @override
  void didUpdateWidget(covariant _LoginForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIdentifier != null &&
        widget.initialIdentifier != oldWidget.initialIdentifier &&
        widget.initialIdentifier!.isNotEmpty) {
      _mobileCtrl.text = widget.initialIdentifier!;
    }
  }

  @override
  void dispose() {
    _mobileCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signInWithMobile(
            mobile: _mobileCtrl.text,
            password: _passCtrl.text,
            remember: _remember,
          );
      if (!mounted) return;
      context.go('/dashboard');
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(appConfigProvider);
    final allowEmailSignIn = !cfg.isDemo;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.verifiedEmail != null &&
              widget.verifiedEmail!.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: UbtColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: UbtColors.accent.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: UbtColors.accentDeep,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Email verified (${widget.verifiedEmail}). Enter your password to sign in.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: UbtColors.accentDeep,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Text('Sign in', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            allowEmailSignIn
                ? 'Sign in with your email (or mobile if Edge Function is deployed).'
                : 'Use your registered mobile number.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _mobileCtrl,
            keyboardType: allowEmailSignIn
                ? TextInputType.emailAddress
                : TextInputType.number,
            maxLength: allowEmailSignIn ? 120 : 10,
            inputFormatters: allowEmailSignIn
                ? null
                : [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: allowEmailSignIn ? 'Email or mobile' : 'Mobile number',
              hintText: allowEmailSignIn
                  ? 'you@example.com or 9876543210'
                  : '9876543210',
              prefixIcon: Icon(
                allowEmailSignIn ? Icons.person_outline : Icons.phone_outlined,
              ),
              counterText: '',
            ),
            validator: (v) {
              if (allowEmailSignIn && (v ?? '').contains('@')) {
                return UbtFormatters.validateEmail(v);
              }
              return UbtFormatters.validateIndianMobile(v);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _passCtrl,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: '••••••••',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
            validator: (v) {
              if (v == null || v.length < 6) {
                return 'Password must be at least 6 characters';
              }
              if (v.length > 128) return 'Password too long';
              return null;
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _remember = !_remember),
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _remember,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) => setState(() => _remember = v ?? true),
                      ),
                      const Flexible(
                        child: Text(
                          'Remember me',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.onForgot,
                child: const Text('Forgot password?'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Sign in'),
          ),
        ],
      ),
    );
  }
}

class _RegisterForm extends ConsumerStatefulWidget {
  const _RegisterForm({
    required this.onVerified,
    required this.onSwitchToLogin,
  });
  final ValueChanged<String> onVerified;
  final ValueChanged<String> onSwitchToLogin;

  @override
  ConsumerState<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends ConsumerState<_RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _referralCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _showOtp = false;
  bool _linkConfirmation = false;
  bool _busy = false;
  bool _resending = false;
  bool _showPass = false;
  bool _showConfirm = false;
  bool _acceptedTerms = true;
  int _countdown = 60;
  Timer? _timer;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _referralCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _countdown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _countdown <= 0) {
        t.cancel();
        return;
      }
      setState(() => _countdown -= 1);
    });
  }

  Future<void> _submitRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_acceptedTerms) {
      setState(
        () => _error =
            'Please accept the Terms & Conditions and Privacy Policy to continue.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final outcome = await ref
          .read(authRepositoryProvider)
          .signUp(
            fullName: _nameCtrl.text.trim(),
            mobile: _mobileCtrl.text.trim(),
            email: _emailCtrl.text.trim().toLowerCase(),
            password: _passCtrl.text,
            referralCode: _referralCtrl.text.trim().isEmpty
                ? null
                : _referralCtrl.text.trim().toUpperCase(),
          );
      if (!mounted) return;
      final isLink = outcome == SignUpOutcome.confirmationLinkSent;
      setState(() {
        _showOtp = true;
        _linkConfirmation = isLink;
        _otpCtrl.clear();
      });
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isLink
                ? 'Verification code and confirmation link sent to ${_emailCtrl.text.trim().toLowerCase()}.'
                : 'Verification code sent to ${_emailCtrl.text.trim().toLowerCase()}.',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpCtrl.text.trim();
    if (!RegExp(r'^\d{6,8}$').hasMatch(code)) {
      setState(() => _error = 'Please enter the 6–8 digit verification code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = _emailCtrl.text.trim().toLowerCase();
      final session = await ref
          .read(authRepositoryProvider)
          .verifyEmailOtp(email: email, otp: code);
      if (!mounted) return;

      if (session != null) {
        ref
            .read(authControllerProvider.notifier)
            .setAuthenticatedSession(session);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account verified! Welcome to UBT Pay.'),
          ),
        );
        if (GoRouter.maybeOf(context) != null) {
          context.go('/dashboard');
        } else {
          widget.onVerified(email);
        }
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email verified! Please sign in to continue.'),
        ),
      );
      widget.onVerified(email);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendOtp() async {
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .resendEmailOtp(
            email: _emailCtrl.text.trim().toLowerCase(),
            name: _nameCtrl.text.trim(),
          );
      if (!mounted) return;
      _otpCtrl.clear();
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _linkConfirmation
                ? 'Confirmation email resent'
                : 'Verification code resent',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  bool get _hasExistingAccountError {
    final err = _error ?? '';
    return RegExp(
      r'already exists|already registered',
      caseSensitive: false,
    ).hasMatch(err);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cleanEmail = _emailCtrl.text.trim().toLowerCase();

    if (_showOtp) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _StepProgressHeader(step: 2),
          const SizedBox(height: 18),
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.mark_email_read_outlined,
                size: 30,
                color: cs.primary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _linkConfirmation ? 'Confirm your email' : 'Verify Email',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            _linkConfirmation
                ? 'Enter the verification code sent to your inbox, or tap the confirmation link in the email.'
                : 'Enter the 6 to 8-digit verification code sent to your email.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(Icons.mail_outline, size: 16, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    cleanEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _showOtp = false;
                          _error = null;
                        }),
                  child: const Text('Edit'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 8,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _busy ? null : _verifyOtp(),
            style: const TextStyle(
              fontSize: 22,
              letterSpacing: 4,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(
              hintText: 'Verification code',
              helperText: 'Enter the 6–8 digit code from your email',
              counterText: '',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            _AuthErrorBanner(message: _error!),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _verifyOtp,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Verify code'),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: (_countdown > 0 || _resending || _busy)
                  ? null
                  : _resendOtp,
              child: Text(
                _resending
                    ? 'Sending...'
                    : _countdown > 0
                    ? 'Resend in ${_countdown}s'
                    : (_linkConfirmation
                          ? 'Resend confirmation email'
                          : 'Resend Code'),
              ),
            ),
          ),
          if (_linkConfirmation) ...[
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : () => widget.onVerified(cleanEmail),
              child: const Text("I've confirmed — Sign in"),
            ),
          ],
        ],
      );
    }

    final pass = _passCtrl.text;
    final confirmMatches =
        _confirmCtrl.text.isNotEmpty && _confirmCtrl.text == pass;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _StepProgressHeader(step: 1),
          const SizedBox(height: 16),
          Text(
            'Create your account',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Register with your mobile number & email to activate your UBT Pay wallet.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Full name',
              hintText: 'Aarav Sharma',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) {
              final clean = (v ?? '').trim();
              if (clean.length < 2) return 'Enter your full name';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _mobileCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Mobile number',
              hintText: '9876543210',
              prefixText: '+91 ',
              prefixIcon: Icon(Icons.phone_outlined),
              counterText: '',
            ),
            validator: UbtFormatters.validateIndianMobile,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email address',
              hintText: 'you@example.com',
              helperText: 'Used for OTP verification & account recovery',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: UbtFormatters.validateEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passCtrl,
            obscureText: !_showPass,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _showPass ? 'Hide password' : 'Show password',
                icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _showPass = !_showPass),
              ),
            ),
            validator: (v) {
              if (v == null || v.length < 8) return 'Use at least 8 characters';
              if (!RegExp(r'[A-Za-z]').hasMatch(v)) {
                return 'Include at least one letter';
              }
              if (!RegExp(r'\d').hasMatch(v)) {
                return 'Include at least one number';
              }
              return null;
            },
          ),
          if (pass.isNotEmpty) ...[
            const SizedBox(height: 8),
            _PasswordStrengthMeter(password: pass),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmCtrl,
            obscureText: !_showConfirm,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (confirmMatches)
                    const Icon(
                      Icons.check_circle_outline,
                      color: UbtColors.accentDeep,
                      size: 18,
                    ),
                  IconButton(
                    tooltip: _showConfirm ? 'Hide password' : 'Show password',
                    icon: Icon(
                      _showConfirm ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _showConfirm = !_showConfirm),
                  ),
                ],
              ),
            ),
            validator: (v) =>
                v != _passCtrl.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _referralCtrl,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            maxLength: 16,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Referral code (optional)',
              hintText: 'PAYXXXXXX',
              prefixIcon: Icon(Icons.card_giftcard_outlined),
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: _acceptedTerms,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => setState(() {
                  _acceptedTerms = v ?? false;
                  if (_acceptedTerms) _error = null;
                }),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      Text(
                        'I agree to the',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      InkWell(
                        onTap: () => context.push('/terms-and-conditions'),
                        child: Text(
                          'Terms & Conditions',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: cs.primary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      Text('and', style: Theme.of(context).textTheme.bodySmall),
                      InkWell(
                        onTap: () => context.push('/privacy-policy'),
                        child: Text(
                          'Privacy Policy',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: cs.primary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            _AuthErrorBanner(
              message: _error!,
              actionLabel: _hasExistingAccountError ? 'Sign in instead' : null,
              onAction: _hasExistingAccountError
                  ? () => widget.onSwitchToLogin(
                      _emailCtrl.text.trim().isNotEmpty
                          ? _emailCtrl.text.trim().toLowerCase()
                          : _mobileCtrl.text.trim(),
                    )
                  : null,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submitRegister,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Create account'),
          ),
        ],
      ),
    );
  }
}

class _StepProgressHeader extends StatelessWidget {
  const _StepProgressHeader({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final step2Active = step >= 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _StepDot(
                number: 1,
                label: 'Details',
                active: true,
                completed: step2Active,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StepDot(
                number: 2,
                label: 'Verify email',
                active: step2Active,
                completed: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: step2Active ? 1.0 : 0.5,
            minHeight: 4,
            color: cs.primary,
            backgroundColor: cs.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.number,
    required this.label,
    required this.active,
    required this.completed,
  });

  final int number;
  final String label;
  final bool active;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bgColor = completed
        ? UbtColors.accentDeep
        : active
        ? cs.primary
        : cs.surfaceContainerHighest;
    final fgColor = (active || completed) ? Colors.white : cs.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
          child: completed
              ? const Icon(Icons.check, size: 13, color: Colors.white)
              : Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: fgColor,
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? cs.onSurface : cs.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _PasswordStrengthMeter extends StatelessWidget {
  const _PasswordStrengthMeter({required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    final hasLen = password.length >= 8;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasDigit = RegExp(r'\d').hasMatch(password);
    final hasSpecial = RegExp(r'[^A-Za-z0-9]').hasMatch(password);

    final score =
        (hasLen ? 1 : 0) +
        (hasLetter ? 1 : 0) +
        (hasDigit ? 1 : 0) +
        (hasSpecial && password.length >= 10 ? 1 : 0);

    final label = score <= 1
        ? 'Weak'
        : score == 2
        ? 'Fair'
        : score == 3
        ? 'Good'
        : 'Strong';
    final color = score <= 1
        ? Theme.of(context).colorScheme.error
        : score == 2
        ? UbtColors.warning
        : UbtColors.accentDeep;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (score / 4).clamp(0.15, 1.0),
                  minHeight: 5,
                  color: color,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _ReqBadge(label: '8+ chars', met: hasLen),
            _ReqBadge(label: 'Letter', met: hasLetter),
            _ReqBadge(label: 'Number', met: hasDigit),
          ],
        ),
      ],
    );
  }
}

class _ReqBadge extends StatelessWidget {
  const _ReqBadge({required this.label, required this.met});
  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color = met
        ? UbtColors.accentDeep
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.errorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.error.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, size: 18, color: cs.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ForgotForm extends ConsumerStatefulWidget {
  const _ForgotForm({required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<_ForgotForm> createState() => _ForgotFormState();
}

class _ForgotFormState extends ConsumerState<_ForgotForm> {
  final _formKey = GlobalKey<FormState>();
  final _mobileCtrl = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _mobileCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(mobile: _mobileCtrl.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return Column(
        children: [
          const Icon(
            Icons.mark_email_unread_outlined,
            size: 48,
            color: UbtColors.accentDeep,
          ),
          const SizedBox(height: 12),
          Text(
            'Check your email',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            "If that mobile number is registered with us, we've sent a password reset link to the email on the account. The link expires in one hour.",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: widget.onBack,
              child: const Text('Back to sign in'),
            ),
          ),
        ],
      );
    }

    final cfg = ref.watch(appConfigProvider);
    final allowEmailReset = !cfg.isDemo;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Back'),
            ),
          ),
          Text(
            'Reset your password',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            allowEmailReset
                ? "Enter your registered mobile or email and we'll send you a reset link."
                : "Enter your registered mobile number and we'll email you a reset link.",
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _mobileCtrl,
            keyboardType: allowEmailReset
                ? TextInputType.emailAddress
                : TextInputType.number,
            maxLength: allowEmailReset ? 120 : 10,
            inputFormatters: allowEmailReset
                ? null
                : [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: allowEmailReset ? 'Mobile or email' : 'Mobile number',
              hintText: allowEmailReset ? 'you@example.com' : '9876543210',
              prefixIcon: Icon(
                allowEmailReset ? Icons.person_outline : Icons.phone_outlined,
              ),
              counterText: '',
            ),
            validator: (v) {
              if (allowEmailReset && (v ?? '').contains('@')) {
                return UbtFormatters.validateEmail(v);
              }
              return UbtFormatters.validateIndianMobile(v);
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Send reset link'),
          ),
        ],
      ),
    );
  }
}
