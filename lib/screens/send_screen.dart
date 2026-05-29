import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/friend.dart';
import 'package:voicetap/screens/contacts_screen.dart';
import 'package:voicetap/services/tap_service.dart';
import 'package:voicetap/services/friend_service.dart';
import 'package:voicetap/services/tts_service.dart';
import 'package:voicetap/widgets/voice_cloning_dialog.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class SendScreen extends StatefulWidget {
  const SendScreen({super.key});

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _isSending = false;
  String _selectedVoice = 'Aurora';
  String? _clonedVoiceUrl;
  final Set<String> _selectedRecipientIds = {};

  Future<void> _navigateAndSelectFriends() async {
    final List<VoiceTapFriend>? result = await Navigator.push<List<VoiceTapFriend>>(
      context,
      MaterialPageRoute(builder: (_) => const ContactsScreen()),
    );
    if (result != null && mounted) {
      setState(() {
        for (var friend in result) {
          _selectedRecipientIds.add(friend.id);
        }
      });
    }
  }

  final List<Map<String, dynamic>> _voiceOptions = [
    {'name': 'Aurora', 'icon': Icons.flare_rounded, 'color': AppTheme.primary},
    {'name': 'Echo', 'icon': Icons.waves_rounded, 'color': AppTheme.secondary},
    {'name': 'Cyber', 'icon': Icons.bolt_rounded, 'color': AppTheme.neonCyan},
    {'name': 'Shadow', 'icon': Icons.lens_blur_rounded, 'color': AppTheme.textMed},
    {'name': 'My Voice', 'icon': Icons.face_retouching_natural_rounded, 'color': AppTheme.primary},
  ];

  Future<void> _cloneMyVoice() async {
    final String? url = await showDialog<String>(
      context: context,
      builder: (context) => const VoiceCloningDialog(),
    );

    if (url != null) {
      setState(() {
        _clonedVoiceUrl = url;
        _selectedVoice = 'My Voice';
      });
      HapticFeedback.heavyImpact();
    }
  }

  void _handleSend() async {
    final tts = Provider.of<TTSService>(context, listen: false);
    final tapService = Provider.of<TapService>(context, listen: false);
    
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSending = true);
    HapticFeedback.mediumImpact();

    try {
      final speakerWav = _selectedVoice == 'My Voice' ? _clonedVoiceUrl : null;
      final filePath = await tts.synthesizeToFile(text, speakerWav: speakerWav);
      
      // On iOS, if synthesizeToFile fails, create a text file placeholder
      File? audioFile;
      if (filePath == null) {
        print('SendScreen: TTS file generation failed, creating text placeholder for iOS');
        final tempDir = await getTemporaryDirectory();
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final textFilePath = '${tempDir.path}/tap_text_$timestamp.txt';
        audioFile = File(textFilePath);
        await audioFile.writeAsString(text);
      } else {
        audioFile = File(filePath);
      }

      // If no recipients selected, use 'all' for broadcast
      final recipients = _selectedRecipientIds.isEmpty ? ['all'] : _selectedRecipientIds.toList();

      for (final recipientId in recipients) {
        await tapService.sendTap(
          recipientId: recipientId,
          text: text,
          audioFile: audioFile,
        );
      }

      if (mounted) {
        _controller.clear();
        _selectedRecipientIds.clear();
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Tap Sent into the void.', style: TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: AppTheme.primary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } on TapLimitException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppTheme.accent,
            action: SnackBarAction(
              label: 'UPGRADE',
              textColor: Colors.white,
              onPressed: () {
                // TODO: Navigate to premium screen
              },
            ),
          ),
        );
      }
    } catch (e) {
      print('SendScreen Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Transmission failed: $e'),
            backgroundColor: AppTheme.accent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final friendService = Provider.of<FriendService>(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('VOICETAP'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_rounded, color: AppTheme.textHigh),
            onPressed: _navigateAndSelectFriends,
          ),
        ],
      ),
      body: DynamicAura(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                const Text(
                  'Send VoiceTap',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.textHigh,
                    letterSpacing: -1.0,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  _selectedRecipientIds.length > 1 
                    ? 'BROADCAST TO ${_selectedRecipientIds.length}' 
                    : 'RECIPIENT',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.textLow,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 60,
                  child: StreamBuilder<List<VoiceTapFriend>>(
                    stream: friendService.getFriends(),
                    builder: (context, snapshot) {
                      final friends = snapshot.data ?? [];
                      return ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: friends.length + 1,
                        itemBuilder: (context, index) {
                          if (index == friends.length) {
                            return GestureDetector(
                              onTap: _navigateAndSelectFriends,
                              child: Container(
                                margin: const EdgeInsets.only(right: 12),
                                width: 60,
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppTheme.textLow.withOpacity(0.3), width: 2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.add, color: AppTheme.textLow),
                              ),
                            );
                          }
                          final friend = friends[index];
                          final isSelected = _selectedRecipientIds.contains(friend.id);
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedRecipientIds.remove(friend.id);
                                } else {
                                  _selectedRecipientIds.add(friend.id);
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.only(right: 12),
                              width: 60,
                              decoration: BoxDecoration(
                                color: isSelected ? AppTheme.primary.withOpacity(0.2) : AppTheme.surface.withOpacity(0.5),
                                border: Border.all(
                                  color: isSelected ? AppTheme.primary : Colors.transparent,
                                  width: 2,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  friend.name[0],
                                  style: TextStyle(
                                    color: isSelected ? AppTheme.primary : AppTheme.textMed,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 32),
                const Text(
                  'VOICE IDENTITY',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textLow,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _voiceOptions.length,
                    itemBuilder: (context, index) {
                      final voice = _voiceOptions[index];
                      final isSelected = _selectedVoice == voice['name'];
                      return GestureDetector(
                        onTap: () {
                          if (voice['name'] == 'My Voice' && _clonedVoiceUrl == null) {
                            _cloneMyVoice();
                          } else {
                            setState(() => _selectedVoice = voice['name']);
                            HapticFeedback.selectionClick();
                          }
                        },
                        onLongPress: () {
                          if (voice['name'] == 'My Voice') {
                            _cloneMyVoice();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 80,
                          margin: const EdgeInsets.only(right: 16),
                          decoration: BoxDecoration(
                            color: isSelected ? voice['color'].withOpacity(0.15) : AppTheme.surface.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected ? voice['color'] : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                voice['icon'],
                                color: isSelected ? voice['color'] : AppTheme.textLow,
                                size: 28,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                voice['name'],
                                style: TextStyle(
                                  color: isSelected ? AppTheme.textHigh : AppTheme.textLow,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: Stack(
                    children: [
                      GlassContainer(
                        padding: const EdgeInsets.all(4),
                        child: TextField(
                          controller: _controller,
                          maxLines: null,
                          expands: true,
                          maxLength: 280,
                          onChanged: (text) => setState(() {}),
                          textAlignVertical: TextAlignVertical.top,
                          style: const TextStyle(fontSize: 18, color: AppTheme.textHigh, height: 1.5),
                          decoration: const InputDecoration(
                            hintText: 'Type a message to be spoken...',
                            hintStyle: TextStyle(color: AppTheme.textLow),
                            fillColor: Colors.transparent,
                            filled: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            counterText: '', // Hide default counter to use custom one
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 12,
                        right: 16,
                        child: Text(
                          '${_controller.text.length} / 280',
                          style: TextStyle(
                            color: _controller.text.length >= 250 
                              ? AppTheme.accent 
                              : AppTheme.textLow,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.only(right: 70), // Space for VTA FAB
                  child: ElevatedButton(
                    onPressed: _isSending ? null : _handleSend,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      backgroundColor: AppTheme.primary,
                      shadowColor: AppTheme.primary.withOpacity(0.4),
                      elevation: 10,
                    ),
                    child: _isSending
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'SEND TAP',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.0,
                                ),
                              ),
                              SizedBox(width: 10),
                              Icon(Icons.send_rounded, size: 20),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
