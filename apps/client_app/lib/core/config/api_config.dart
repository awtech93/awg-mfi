/// Self-hosted On-Premise API connection coordinates for the MFI Client App.
/// Zero Supabase or external SaaS dependencies.
class MfiApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api/v1',
  );

  static const bool allowDemoOfflineFallback = bool.fromEnvironment(
    'ALLOW_DEMO_FALLBACK',
    defaultValue: true,
  );
}
