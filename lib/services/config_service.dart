class AppConfig {
  // API Backend
  static const String apiBaseUrl = 'http://localhost:8000';  // Change for production
  
  // MinIO (Audio Storage)
  static const String minioEndpoint = 'http://149.102.155.247:9000';
  static const String minioAccessKey = 'your_key';
  static const String minioSecretKey = 'your_secret';
  static const String minioBucket = 'voicetap-audio';

  // ntfy (Push Notifications)
  static const String ntfyEndpoint = 'https://ntfy.feendesk.com';

  // Legacy endpoints (unused)
  static const String postgrestEndpoint = 'https://api.yourvps.com';
  static const String postgrestApiKey = 'YOUR_SUPABASE_OR_POSTGREST_KEY';
  static const String openVoiceOsEndpoint = 'https://voice.yourvps.com';

  // Feature Toggles
  static const bool useSelfHosted = false;  // Set to true to use legacy self-hosted mode
  static const bool useBackendApi = false;  // Set to false for mock mode (OTP: 123456)
  static const bool allowInsecureSsl = true;
}
