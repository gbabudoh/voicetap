import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/services/auth_service.dart';
import 'package:voicetap/screens/otp_screen.dart';
import 'package:voicetap/screens/location_screen.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  void _handleContinue() async {
    final auth = Provider.of<AuthService>(context, listen: false);
    final phoneSuffix = _phoneController.text.trim();
    final phone = '${auth.pendingCountryCode ?? ""} $phoneSuffix'.trim();

    if (phoneSuffix.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your phone number')),
      );
      return;
    }

    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();

    // Use startRegistration with empty name for login (backend handles existing users)
    await auth.startRegistration('', phone);

    if (mounted) {
      setState(() => _isLoading = false);
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const OtpScreen(),
          transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.textHigh),
                ),
                const SizedBox(height: 48),
                const Text(
                  'Welcome Back',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textHigh,
                    letterSpacing: -1.0,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Enter your phone number to sign in.',
                  style: TextStyle(color: AppTheme.textLow, fontSize: 16),
                ),
                const SizedBox(height: 16),
                // Country selector
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LocationScreen(isFromLogin: true)),
                    );
                  },
                  child: GlassContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    borderRadius: 20,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(auth.pendingCountryFlag ?? '🌍', style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 8),
                        Text(
                          auth.pendingCountry ?? 'Select Country',
                          style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down, color: AppTheme.primary, size: 16),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                const Text(
                  'MOBILE NUMBER',
                  style: TextStyle(
                    color: AppTheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 12),
                GlassContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  borderRadius: 16,
                  child: TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppTheme.textHigh, fontSize: 18),
                    decoration: InputDecoration(
                      prefixText: auth.pendingCountryCode != null ? '${auth.pendingCountryCode} ' : '',
                      prefixStyle: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
                      hintText: auth.pendingCountryHint ?? '(555) 000-0000',
                      hintStyle: const TextStyle(color: AppTheme.textLow),
                      border: InputBorder.none,
                    ),
                    onChanged: (_) => HapticFeedback.selectionClick(),
                  ),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: _isLoading ? null : _handleContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    minimumSize: const Size.fromHeight(68),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  child: _isLoading 
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'SEND CODE',
                        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5),
                      ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
