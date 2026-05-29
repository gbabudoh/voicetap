import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/services/auth_service.dart';
import 'package:voicetap/screens/welcome_screen.dart';
import 'package:voicetap/screens/subscription_screen.dart';
import 'package:voicetap/screens/scheduled_taps_screen.dart';
import 'package:voicetap/screens/vta_screen.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';
import 'package:voicetap/widgets/voice_cloning_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _contactsPermissionGranted = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final status = await Permission.contacts.status;
    if (mounted) {
      setState(() => _contactsPermissionGranted = status.isGranted);
    }
  }

  Future<void> _toggleContactsPermission() async {
    if (_contactsPermissionGranted) {
      // Cannot "un-grant" via code, show settings dialog
      _showPermissionSettingsDialog();
    } else {
      final status = await Permission.contacts.request();
      if (mounted) {
        setState(() => _contactsPermissionGranted = status.isGranted);
        if (status.isPermanentlyDenied) {
          _showPermissionSettingsDialog();
        }
      }
    }
  }

  void _showPermissionSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Contact Permission', style: TextStyle(color: AppTheme.textHigh)),
        content: const Text(
          'To manage contact access, please open your system settings.',
          style: TextStyle(color: AppTheme.textMed),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textLow)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Settings', style: TextStyle(color: AppTheme.primary)),
          ),
        ],
      ),
    );
  }

  void _openVoiceCloning() async {
    HapticFeedback.mediumImpact();
    final url = await showDialog<String>(
      context: context,
      builder: (context) => const VoiceCloningDialog(),
    );
    if (url != null && mounted) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice Clone Saved Successfully!')),
      );
    }
  }

  void _showHelp() {
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.help_outline_rounded, color: AppTheme.primary, size: 48),
              const SizedBox(height: 16),
              const Text('VoiceTap Help', style: TextStyle(color: AppTheme.textHigh, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              const Text(
                '• Tape "Send" to broadcast a message.\n'
                '• Taps last for 24 hours only.\n'
                '• Long-press "My Voice" to re-clone.\n'
                '• All data is stored on your private VPS.',
                style: TextStyle(color: AppTheme.textMed, height: 1.5),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTerms() {
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Terms & Privacy', style: TextStyle(color: AppTheme.textHigh, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              const Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    'VoiceTap is a private-first communication tool. Your voice data is processed on your self-hosted VPS and never touches third-party servers. Taps are ephemeral and automatically purged from your database after 24 hours. By using this service, you agree to secure your own VPS credentials.',
                    style: TextStyle(color: AppTheme.textMed, height: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close', style: TextStyle(color: AppTheme.primary)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSignOut() {
    HapticFeedback.heavyImpact();
    final auth = Provider.of<AuthService>(context, listen: false);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Sign Out?', style: TextStyle(color: AppTheme.textHigh)),
        content: const Text('This will end your current session on this device.', style: TextStyle(color: AppTheme.textMed)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textLow)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await auth.signOut();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text('Sign Out', style: TextStyle(color: AppTheme.accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                const Text(
                  'SETTINGS & ACCOUNT',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Manage your voice and preferences.',
                  style: TextStyle(color: AppTheme.textLow, fontSize: 16),
                ),
                const SizedBox(height: 32),
                
                _buildSectionHeader('ACCOUNT PROFILE'),
                const SizedBox(height: 16),
                Consumer<AuthService>(
                  builder: (context, auth, _) => GlassContainer(
                    padding: const EdgeInsets.all(24),
                    borderRadius: 24,
                    opacity: 0,
                    blur: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppTheme.primary.withOpacity(0.1),
                              child: Text(
                                auth.userName?.isNotEmpty == true ? auth.userName![0].toUpperCase() : '?',
                                style: const TextStyle(color: AppTheme.primary, fontSize: 24, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    auth.userName ?? 'No Name Set',
                                    style: const TextStyle(color: AppTheme.textHigh, fontSize: 20, fontWeight: FontWeight.bold),
                                  ),
                                  const Text(
                                    'Verified Identity',
                                    style: TextStyle(color: AppTheme.primary, fontSize: 12, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Divider(color: AppTheme.textLow.withOpacity(0.2)),
                        const SizedBox(height: 16),
                        _buildProfileField('Name:', auth.userName ?? '—'),
                        const SizedBox(height: 12),
                        _buildProfileField('Number:', auth.phoneNumber ?? '—'),
                        const SizedBox(height: 12),
                        _buildProfileField(
                          'Region:', 
                          '${auth.selectedCountryFlag ?? ""} ${auth.selectedCountry ?? "—"}',
                          isRegion: true,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),
                _buildSectionHeader('VOICE IDENTITY'),
                const SizedBox(height: 16),
                _buildSettingsTile(
                  icon: Icons.face_retouching_natural_rounded,
                  title: 'Clone My Voice',
                  subtitle: 'Record or update your 15-second sample.',
                  onTap: _openVoiceCloning,
                ),
                
                const SizedBox(height: 32),
                _buildSectionHeader('SUPER APP FEATURES'),
                const SizedBox(height: 16),
                _buildSettingsTile(
                  icon: Icons.assistant_rounded,
                  title: 'VTA - VoiceTap Agent',
                  subtitle: 'Your voice-powered personal assistant.',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const VTAScreen()),
                  ),
                ),
                _buildSettingsTile(
                  icon: Icons.star_rounded,
                  title: 'VoiceTap Premium',
                  subtitle: 'Unlock ad-free experience and more.',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                  ),
                ),
                _buildSettingsTile(
                  icon: Icons.schedule_rounded,
                  title: 'Scheduled Taps',
                  subtitle: 'View and manage scheduled messages.',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ScheduledTapsScreen()),
                  ),
                ),
                
                const SizedBox(height: 32),
                _buildSectionHeader('PREFERENCES'),
                const SizedBox(height: 16),
                _buildSettingsTile(
                  icon: Icons.help_outline_rounded,
                  title: 'Help Center',
                  subtitle: 'FAQs and support guides.',
                  onTap: _showHelp,
                ),
                _buildPermissionToggle(
                  icon: Icons.contacts_rounded,
                  title: 'Sync Contacts',
                  subtitle: 'Find and connect with friends.',
                  value: _contactsPermissionGranted,
                  onChanged: (val) => _toggleContactsPermission(),
                ),
                _buildSettingsTile(
                  icon: Icons.description_outlined,
                  title: 'Terms & Privacy',
                  subtitle: 'Legal information and data usage.',
                  onTap: _showTerms,
                ),
                _buildSettingsTile(
                  icon: Icons.logout_rounded,
                  title: 'Sign Out',
                  subtitle: 'Safely exit your current session.',
                  onTap: _handleSignOut,
                ),
                
                const SizedBox(height: 60),
                const Center(
                  child: Text(
                    'VOICETAP v1.0.0\nSelf-Hosted Edition',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textLow, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppTheme.primary,
        fontSize: 12,
        fontWeight: FontWeight.w900,
        letterSpacing: 2.0,
      ),
    );
  }

  Widget _buildThemeToggle({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Function(bool) onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassContainer(
        opacity: 0,
        blur: 0,
        child: SwitchListTile(
          value: value,
          onChanged: onChanged,
          secondary: Icon(icon, color: AppTheme.primary),
          title: Text(title, style: const TextStyle(color: AppTheme.textHigh, fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppTheme.textLow, fontSize: 12)),
          activeThumbColor: AppTheme.primary,
          activeTrackColor: AppTheme.primary.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  Widget _buildPermissionToggle({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Function(bool) onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassContainer(
        opacity: 0,
        blur: 0,
        child: SwitchListTile(
          value: value,
          onChanged: onChanged,
          secondary: Icon(icon, color: AppTheme.primary),
          title: Text(title, style: const TextStyle(color: AppTheme.textHigh, fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppTheme.textLow, fontSize: 12)),
          activeColor: AppTheme.primary,
          activeTrackColor: AppTheme.primary.withOpacity(0.3),
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassContainer(
        opacity: 0,
        blur: 0,
        child: ListTile(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          leading: Icon(icon, color: AppTheme.primary),
          title: Text(title, style: const TextStyle(color: AppTheme.textHigh, fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppTheme.textLow, fontSize: 12)),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.textLow),
        ),
      ),
    );
  }

  Widget _buildProfileField(String label, String value, {bool isRegion = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.textLow, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: isRegion ? AppTheme.primary : AppTheme.textHigh,
              fontSize: 14,
              fontWeight: isRegion ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
