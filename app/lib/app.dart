import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/app_providers.dart';

class UbtPayApp extends ConsumerStatefulWidget {
  const UbtPayApp({super.key});

  @override
  ConsumerState<UbtPayApp> createState() => _UbtPayAppState();
}

class _UbtPayAppState extends ConsumerState<UbtPayApp>
    with WidgetsBindingObserver {
  StreamSubscription<Uri>? _linkSub;
  StreamSubscription<supa.AuthState>? _supaAuthSub;
  ProviderSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupDeepLinks();
    _setupSecurityLocationHooks();
  }

  void _setupSecurityLocationHooks() {
    _authSub = ref.listenManual<AuthState>(authControllerProvider, (
      prev,
      next,
    ) {
      if (next.isAuthenticated && !(prev?.isAuthenticated ?? false)) {
        Future.microtask(() {
          if (!mounted) return;
          ref
              .read(securityLocationTrackerProvider)
              .captureAndStore(
                event: 'session_location',
                force: true,
                requestPermission: true,
              );
        });
      } else if (!next.isAuthenticated && (prev?.isAuthenticated ?? false)) {
        ref.read(securityLocationTrackerProvider).resetSession();
      }
    }, fireImmediately: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(authControllerProvider).isAuthenticated) {
      unawaited(
        ref
            .read(securityLocationTrackerProvider)
            .captureAndStore(
              event: 'app_resume_location',
              requestPermission: false,
            ),
      );
    }
  }

  void _setupDeepLinks() {
    if (kIsWeb) return;
    final config = ref.read(appConfigProvider);
    final appLinks = AppLinks();

    Future<void> handleUri(Uri uri) async {
      if (uri.host == 'reset-password' || uri.path.contains('reset-password')) {
        if (!config.isDemo && config.hasRemoteConfig) {
          try {
            await supa.Supabase.instance.client.auth.getSessionFromUrl(uri);
          } catch (_) {}
        }
        ref.read(authControllerProvider.notifier).markRecoveryReady();
        ref.read(goRouterProvider).go('/reset-password');
        return;
      }
      if (uri.host == 'auth-callback' ||
          uri.queryParameters.containsKey('code') ||
          uri.fragment.contains('access_token')) {
        if (!config.isDemo && config.hasRemoteConfig) {
          try {
            await supa.Supabase.instance.client.auth.getSessionFromUrl(uri);
            await ref.read(authControllerProvider.notifier).restore();
          } catch (_) {}
        }
      }
    }

    appLinks
        .getInitialLink()
        .then((uri) {
          if (uri != null) handleUri(uri);
        })
        .catchError((_) {});

    _linkSub = appLinks.uriLinkStream.listen(handleUri, onError: (_) {});

    if (!config.isDemo && config.hasRemoteConfig) {
      try {
        _supaAuthSub = supa.Supabase.instance.client.auth.onAuthStateChange
            .listen((data) {
              if (data.event == supa.AuthChangeEvent.passwordRecovery) {
                ref.read(authControllerProvider.notifier).markRecoveryReady();
                ref.read(goRouterProvider).go('/reset-password');
              }
            });
      } catch (_) {
        // Supabase may not be initialized during isolated widget tests.
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.close();
    _linkSub?.cancel();
    _supaAuthSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final config = ref.watch(appConfigProvider);

    return MaterialApp.router(
      title: config.appName,
      debugShowCheckedModeBanner: false,
      theme: UbtTheme.light(),
      darkTheme: UbtTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
