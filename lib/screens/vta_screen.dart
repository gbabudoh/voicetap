import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:voicetap/models/vta_conversation.dart';
import 'package:voicetap/models/vta_intent.dart';
import 'package:voicetap/services/vta_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class VTAScreen extends StatefulWidget {
  const VTAScreen({super.key});

  @override
  State<VTAScreen> createState() => _VTAScreenState();
}

class _VTAScreenState extends State<VTAScreen> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _waveController;
  final ScrollController _scrollController = ScrollController();
  final SpeechToText _speechToText = SpeechToText();
  bool _isRecording = false;
  bool _speechEnabled = false;
  String _partialText = '';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    // Check microphone permission
    var micStatus = await Permission.microphone.status;
    if (micStatus.isDenied) {
      micStatus = await Permission.microphone.request();
    }
    
    if (micStatus.isPermanentlyDenied) {
      // User previously denied, will need to go to settings
      if (mounted) setState(() => _speechEnabled = false);
      return;
    }

    if (!micStatus.isGranted) {
      if (mounted) setState(() => _speechEnabled = false);
      return;
    }

    // Initialize speech recognition (this triggers its own permission dialog)
    _speechEnabled = await _speechToText.initialize(
      onError: (error) => debugPrint('Speech error: ${error.errorMsg}'),
      onStatus: (status) => debugPrint('Speech status: $status'),
    );
    
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveController.dispose();
    _scrollController.dispose();
    _speechToText.cancel();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(child: _buildConversation()),
              _buildVoiceInput(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, color: AppTheme.textHigh),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.7)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.assistant, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VTA',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                  ),
                ),
                Text(
                  'VoiceTap Agent',
                  style: TextStyle(color: AppTheme.textLow, fontSize: 14),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppTheme.textMed),
            onSelected: (value) {
              if (value == 'clear') {
                context.read<VTAService>().clearConversation();
              } else if (value == 'tasks') {
                _showTasksSheet();
              } else if (value == 'notes') {
                _showNotesSheet();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'tasks', child: Text('View Tasks')),
              const PopupMenuItem(value: 'notes', child: Text('View Notes')),
              const PopupMenuItem(value: 'clear', child: Text('Clear Chat')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConversation() {
    return Consumer<VTAService>(
      builder: (context, vta, _) {
        final messages = vta.messages;
        
        if (messages.isEmpty) {
          return _buildWelcome();
        }

        _scrollToBottom();

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          itemCount: messages.length,
          itemBuilder: (context, index) => _buildMessage(messages[index]),
        );
      },
    );
  }

  Widget _buildWelcome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primary.withValues(alpha: 0.1),
                  AppTheme.primary.withValues(alpha: 0.05),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.assistant,
              size: 64,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Hi! I\'m VTA',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.textHigh,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your VoiceTap Agent',
            style: TextStyle(color: AppTheme.textMed, fontSize: 16),
          ),
          const SizedBox(height: 32),
          const Text(
            'Try saying:',
            style: TextStyle(color: AppTheme.textLow, fontSize: 14),
          ),
          const SizedBox(height: 16),
          _buildVoiceHint('🕐', 'What time is it?'),
          _buildVoiceHint('📅', 'Plan my day'),
          _buildVoiceHint('📝', 'Take a note...'),
          _buildVoiceHint('⏰', 'Remind me to...'),
          _buildVoiceHint('✉️', 'Write an email...'),
          _buildVoiceHint('💡', 'I have an idea...'),
        ],
      ),
    );
  }

  Widget _buildVoiceHint(String emoji, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Text(
            '"$text"',
            style: const TextStyle(
              color: AppTheme.textMed,
              fontSize: 14,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessage(VTAMessage message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isUser) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.assistant, color: AppTheme.primary, size: 20),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: message.isUser
                    ? AppTheme.primary
                    : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(message.isUser ? 20 : 4),
                  bottomRight: Radius.circular(message.isUser ? 4 : 20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.content,
                    style: TextStyle(
                      color: message.isUser ? Colors.white : AppTheme.textHigh,
                      fontSize: 15,
                    ),
                  ),
                  if (message.intent != null && !message.isUser) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            message.intent!.type.icon,
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            message.intent!.type.displayName,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (message.isUser) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.person, color: AppTheme.primary, size: 20),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVoiceInput() {
    return Consumer<VTAService>(
      builder: (context, vta, _) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isRecording || _partialText.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _partialText.isEmpty ? 'Listening...' : _partialText,
                    style: TextStyle(
                      color: _partialText.isEmpty ? AppTheme.textLow : AppTheme.textHigh,
                      fontStyle: _partialText.isEmpty ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (vta.isSpeaking)
                    IconButton(
                      onPressed: () => vta.stopSpeaking(),
                      icon: const Icon(Icons.stop_circle),
                      color: AppTheme.primary,
                      iconSize: 32,
                    ),
                  GestureDetector(
                    onTap: () => _isRecording ? _stopRecording() : _startRecording(),
                    child: AnimatedBuilder(
                      animation: _waveController,
                      builder: (context, child) {
                        return Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: _isRecording
                                  ? [Colors.red, Colors.red.shade700]
                                  : [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.8)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (_isRecording ? Colors.red : AppTheme.primary)
                                    .withValues(alpha: 0.4),
                                blurRadius: _isRecording ? 20 + (10 * _waveController.value) : 15,
                                spreadRadius: _isRecording ? 5 * _waveController.value : 0,
                              ),
                            ],
                          ),
                          child: Icon(
                            _isRecording ? Icons.stop : Icons.mic,
                            color: Colors.white,
                            size: 36,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _isRecording ? 'Tap to stop' : 'Tap to speak',
                style: const TextStyle(color: AppTheme.textLow, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _startRecording() async {
    if (!_speechEnabled) {
      // Try to initialize again (will show permission dialogs if needed)
      await _initSpeech();
      
      if (!_speechEnabled) {
        // Still not enabled - permissions were denied
        _showPermissionDialog();
        return;
      }
    }
    
    HapticFeedback.mediumImpact();
    setState(() {
      _isRecording = true;
      _partialText = '';
    });
    _pulseController.repeat(reverse: true);
    
    await _speechToText.listen(
      onResult: (result) {
        setState(() => _partialText = result.recognizedWords);
      },
      listenMode: ListenMode.dictation,
    );
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permissions Required'),
        content: const Text(
          'VTA needs microphone and speech recognition permissions.\n\nPlease enable them in Settings to use voice commands.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    
    HapticFeedback.lightImpact();
    _pulseController.stop();
    
    await _speechToText.stop();
    
    final text = _partialText;
    final vta = context.read<VTAService>();
    
    setState(() {
      _isRecording = false;
      _partialText = '';
    });

    if (text.isNotEmpty) {
      vta.processVoiceInput(text);
    }
  }

  void _showTasksSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Your Tasks',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                  ),
                ),
              ),
              Expanded(
                child: Consumer<VTAService>(
                  builder: (context, vta, _) {
                    return FutureBuilder(
                      future: vta.getTasks(),
                      builder: (context, snapshot) {
                        final tasks = snapshot.data ?? [];
                        if (tasks.isEmpty) {
                          return const Center(
                            child: Text('No tasks yet', style: TextStyle(color: AppTheme.textLow)),
                          );
                        }
                        return ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          itemCount: tasks.length,
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                            return ListTile(
                              leading: Checkbox(
                                value: task.isCompleted,
                                onChanged: (_) => vta.completeTask(task.id),
                                activeColor: AppTheme.primary,
                              ),
                              title: Text(
                                task.title,
                                style: TextStyle(
                                  decoration: task.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => vta.deleteTask(task.id),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotesSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Your Notes',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                  ),
                ),
              ),
              Expanded(
                child: Consumer<VTAService>(
                  builder: (context, vta, _) {
                    return FutureBuilder(
                      future: vta.getNotes(),
                      builder: (context, snapshot) {
                        final notes = snapshot.data ?? [];
                        if (notes.isEmpty) {
                          return const Center(
                            child: Text('No notes yet', style: TextStyle(color: AppTheme.textLow)),
                          );
                        }
                        return ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          itemCount: notes.length,
                          itemBuilder: (context, index) {
                            final note = notes[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                title: Text(
                                  note.title ?? 'Note',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  note.content,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => vta.deleteNote(note.id),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
