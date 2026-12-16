enum AppEnv {
  demo,
  sandbox,
  production;

  static AppEnv fromString(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'production':
        return AppEnv.production;
      case 'sandbox':
        return AppEnv.sandbox;
      default:
        return AppEnv.demo;
    }
  }
}

class AppConfig {
  const AppConfig({
    required this.env,
    required this.appName,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.apiBaseUrl,
    required this.allowDemoFallback,
  });

  final AppEnv env;
  final String appName;
  final String supabaseUrl;
  final String supabasePublishableKey;
  final String apiBaseUrl;
  final bool allowDemoFallback;

  bool get isDemo => env == AppEnv.demo;
  bool get isSandbox => env == AppEnv.sandbox;
  bool get isProduction => env == AppEnv.production;

  bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty && supabasePublishableKey.trim().isNotEmpty;

  bool get hasRemoteConfig => hasSupabaseConfig;

  factory AppConfig.fromEnvironment() {
    const rawEnv = String.fromEnvironment('APP_ENV', defaultValue: 'demo');
    const appName = String.fromEnvironment('APP_NAME', defaultValue: 'UBT Pay');
    const supabaseUrl = String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://ysxklxprjhddxrdjzwsd.supabase.co',
    );
    const supabaseKey = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: '',
    );
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    const allowFallbackRaw = String.fromEnvironment(
      'ALLOW_DEMO_FALLBACK',
      defaultValue: 'false',
    );

    final env = AppEnv.fromString(rawEnv);
    final config = AppConfig(
      env: env,
      appName: appName,
      supabaseUrl: supabaseUrl,
      supabasePublishableKey: supabaseKey,
      apiBaseUrl: apiBaseUrl,
      allowDemoFallback:
          env == AppEnv.demo || allowFallbackRaw.toLowerCase() == 'true',
    );

    // Production must fail closed if remote credentials are absent.
    if (env == AppEnv.production && !config.hasRemoteConfig) {
      throw StateError(
        'Production configuration invalid: SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required.',
      );
    }

    return config;
  }
}
