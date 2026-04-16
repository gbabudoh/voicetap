import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/services/auth_service.dart';
import 'package:voicetap/screens/main_screen.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Auto-focus the first box on entry
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodes[0].requestFocus();
      _startMockAutoFill();
    });
  }

  void _startMockAutoFill() async {
    // Simulate SMS arrival delay
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    // Only auto-fill if the user hasn't started typing
    final currentCode = _controllers.map((c) => c.text).join();
    if (currentCode.isNotEmpty) return;

    final String magicCode = '123456';
    HapticFeedback.mediumImpact();
    
    for (int i = 0; i < magicCode.length; i++) {
      _controllers[i].text = magicCode[i];
    }
    
    setState(() {});
    
    // Autofocus the last field but don't submit
    _focusNodes[5].requestFocus();
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value, int index) {
    if (value.length > 1) {
      // Handle paste or rapid entry
      final code = value.replaceAll(RegExp(r'[^0-9]'), '');
      for (int i = 0; i < code.length && (index + i) < 6; i++) {
        _controllers[index + i].text = code[i];
      }
      
      int nextIndex = index + code.length;
      if (nextIndex >= 6) {
        _focusNodes[5].requestFocus();
      } else {
        _focusNodes[nextIndex].requestFocus();
      }
      setState(() {});
      return;
    }

    if (value.isNotEmpty) {
      HapticFeedback.lightImpact();
      if (index < 5) {
        _focusNodes[index + 1].requestFocus();
      }
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  void _verifyCode() async {
    final code = _controllers.map((c) => c.text).join();
    if (code.length < 6) return;

    setState(() => _isLoading = true);
    
    final auth = Provider.of<AuthService>(context, listen: false);
    final success = await auth.verifyOtp(code);

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        HapticFeedback.heavyImpact();
        Navigator.pushAndRemoveUntil(
          context,
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const MainScreen(),
            transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 1000),
          ),
          (route) => false,
        );
      } else {
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid code. Try 123456'),
            backgroundColor: AppTheme.accent,
          ),
        );
        for (var controller in _controllers) {
          controller.clear();
        }
        _focusNodes[0].requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _controllers.map((c) => c.text).join();
    final isReady = code.length == 6;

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
                  'Verify Code',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textHigh,
                    letterSpacing: -1.0,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'We sent a 6-digit access code to your mobile device. Enter it below to start your journey.',
                  style: TextStyle(color: AppTheme.textLow, fontSize: 16, height: 1.5),
                ),
                const SizedBox(height: 64),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(6, (index) => _buildOtpBox(index)),
                ),
                const SizedBox(height: 48),
                Center(
                  child: TextButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Resending code...')),
                      );
                    },
                    child: Text(
                      "DIDN'T RECEIVE CODE?",
                      style: TextStyle(
                        color: AppTheme.primary.withOpacity(0.7),
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: (isReady && !_isLoading) ? _verifyCode : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    minimumSize: const Size.fromHeight(68),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    disabledBackgroundColor: AppTheme.surface.withOpacity(0.3),
                    elevation: isReady ? 8 : 0,
                  ),
                  child: _isLoading 
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        'CONTINUE',
                        style: TextStyle(
                          fontWeight: FontWeight.w900, 
                          letterSpacing: 1.5,
                          color: isReady ? Colors.white : AppTheme.textLow,
                        ),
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

  Widget _buildOtpBox(int index) {
    bool hasFocus = _focusNodes[index].hasFocus;
    bool hasValue = _controllers[index].text.isNotEmpty;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 50,
      height: 70,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasFocus ? AppTheme.primary : (hasValue ? AppTheme.primary.withOpacity(0.5) : Colors.transparent),
          width: 2,
        ),
        boxShadow: hasFocus ? [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.3),
            blurRadius: 15,
            spreadRadius: 1,
          )
        ] : [],
      ),
      child: GlassContainer(
        borderRadius: 14,
        padding: EdgeInsets.zero,
        opacity: hasValue ? 0.3 : (hasFocus ? 0.2 : 0.05),
        child: Center(
          child: hasValue
              ? Text(
                  _controllers[index].text,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textHigh,
                  ),
                )
              : TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 1,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textHigh,
                  ),
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (value) => _onChanged(value, index),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(1),
                  ],
                ),
        ),
      ),
    );
  }
}
