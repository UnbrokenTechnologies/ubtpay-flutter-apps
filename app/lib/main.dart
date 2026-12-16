import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/config/app_config.dart';

/// Mirrors D:\ubtpay\src\integrations\supabase\client.ts so opaque
/// `sb_publishable_...` keys are never forwarded as bearer JWTs when unauthenticated.
class _SupabaseKeyHttpClient extends http.BaseClient {
  _SupabaseKeyHttpClient(this.publishableKey, [http.Client? inner])
    : _inner = inner ?? http.Client();

  final String publishableKey;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final isOpaqueKey =
        publishableKey.startsWith('sb_publishable_') ||
        publishableKey.startsWith('sb_secret_');
    if (isOpaqueKey &&
        request.headers['Authorization'] == 'Bearer $publishableKey') {
      request.headers.remove('Authorization');
    }
    request.headers.putIfAbsent('apikey', () => publishableKey);
    return _inner.send(request);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.fromEnvironment();
  if (!config.isDemo && config.hasSupabaseConfig) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabasePublishableKey,
      httpClient: _SupabaseKeyHttpClient(config.supabasePublishableKey),
    );
  }

  runApp(const ProviderScope(child: UbtPayApp()));
}
