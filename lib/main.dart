import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/screens/welcome_screen.dart';
import 'package:voicetap/screens/main_screen.dart';
import 'package:voicetap/services/auth_service.dart';
import 'package:voicetap/services/tap_service.dart';
import 'package:voicetap/services/friend_service.dart';
import 'package:voicetap/services/tts_service.dart';
import 'package:voicetap/services/audio_service.dart';
import 'package:voicetap/services/config_service.dart';
import 'package:voicetap/utils/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  if (AppConfig.allowInsecureSsl) {
    HttpOverrides.global = _GlobalHttpOverrides();
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        Provider(create: (_) => TapService()),
        Provider(create: (_) => FriendService()),
        Provider(create: (_) => TTSService()),
        Provider(create: (_) => AudioService()),
      ],
      child: const VoiceTapApp(),
    ),
  );
}

class VoiceTapApp extends StatelessWidget {
  const VoiceTapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VoiceTap',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Consumer<AuthService>(
        builder: (context, auth, _) {
          print('VoiceTapApp: Consumer rebuild - isLoading=${auth.isLoading}, isAuthenticated=${auth.isAuthenticated}');
          if (auth.isLoading) {
            return const Scaffold(
              backgroundColor: Colors.white,
              body: Center(child: CircularProgressIndicator()),
            );
          }
          // Use a key to force rebuild when auth state changes
          return auth.isAuthenticated 
            ? const MainScreen(key: ValueKey('main')) 
            : const WelcomeScreen(key: ValueKey('welcome'));
        },
      ),
    );
  }
}

class _GlobalHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}
