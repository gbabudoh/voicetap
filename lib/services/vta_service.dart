import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:voicetap/models/vta_intent.dart';
import 'package:voicetap/models/vta_task.dart';
import 'package:voicetap/models/vta_note.dart';
import 'package:voicetap/models/vta_email_draft.dart';
import 'package:voicetap/models/vta_conversation.dart';

/// VTA (VoiceTap Agent) - Voice-powered personal assistant
class VTAService extends ChangeNotifier {
  final FlutterTts _tts = FlutterTts();
  final _uuid = const Uuid();
  
  Database? _db;
  VTAConversation? _currentConversation;
  bool _isListening = false;
  bool _isSpeaking = false;
  String _partialTranscript = '';

  VTAService();

  bool get isListening => _isListening;
  bool get isSpeaking => _isSpeaking;
  String get partialTranscript => _partialTranscript;
  VTAConversation? get currentConversation => _currentConversation;
  List<VTAMessage> get messages => _currentConversation?.messages ?? [];

  /// Initialize VTA service
  Future<void> initialize(Database db) async {
    _db = db;
    await _initTTS();
    await _createTables();
    _startNewConversation();
  }

  Future<void> _initTTS() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      notifyListeners();
    });
  }

  Future<void> _createTables() async {
    if (_db == null) return;
    
    await _db!.execute('''
      CREATE TABLE IF NOT EXISTS vta_tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        createdAt TEXT NOT NULL,
        dueAt TEXT,
        reminderAt TEXT,
        isCompleted INTEGER DEFAULT 0,
        priority TEXT DEFAULT 'medium'
      )
    ''');

    await _db!.execute('''
      CREATE TABLE IF NOT EXISTS vta_notes (
        id TEXT PRIMARY KEY,
        content TEXT NOT NULL,
        title TEXT,
        tags TEXT,
        createdAt TEXT NOT NULL,
        updatedAt TEXT,
        isPinned INTEGER DEFAULT 0
      )
    ''');

    await _db!.execute('''
      CREATE TABLE IF NOT EXISTS vta_email_drafts (
        id TEXT PRIMARY KEY,
        toAddress TEXT,
        subject TEXT,
        body TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        isSent INTEGER DEFAULT 0
      )
    ''');
  }

  void _startNewConversation() {
    _currentConversation = VTAConversation(
      id: _uuid.v4(),
      startedAt: DateTime.now(),
    );
    notifyListeners();
  }

  /// Start listening for voice input
  Future<void> startListening() async {
    if (_isListening) return;
    
    _isListening = true;
    _partialTranscript = '';
    notifyListeners();
  }

  /// Stop listening and process the input
  Future<void> stopListening(String transcript) async {
    _isListening = false;
    _partialTranscript = '';
    notifyListeners();

    if (transcript.isNotEmpty) {
      await processVoiceInput(transcript);
    }
  }

  /// Update partial transcript during listening
  void updatePartialTranscript(String text) {
    _partialTranscript = text;
    notifyListeners();
  }

  /// Process voice input and execute appropriate action
  Future<void> processVoiceInput(String text) async {
    // Add user message
    final userMessage = VTAMessage(
      id: _uuid.v4(),
      content: text,
      isUser: true,
    );
    _currentConversation = _currentConversation?.addMessage(userMessage);
    notifyListeners();

    // Classify intent
    final intent = _classifyIntent(text);
    
    // Execute action and get response
    final response = await _executeIntent(intent);
    
    // Add assistant message
    final assistantMessage = VTAMessage(
      id: _uuid.v4(),
      content: response,
      isUser: false,
      intent: intent,
    );
    _currentConversation = _currentConversation?.addMessage(assistantMessage);
    notifyListeners();

    // Speak the response
    await speak(response);
  }

  /// Classify user intent from text (rule-based for on-device processing)
  VTAIntent _classifyIntent(String text) {
    final lower = text.toLowerCase();
    
    // Time queries
    if (_matchesPatterns(lower, [
      'what time', 'current time', 'tell me the time', 'what\'s the time',
      'time is it', 'time now', 'what is the time'
    ])) {
      return VTAIntent(type: VTAIntentType.askTime, rawText: text);
    }

    // Date queries
    if (_matchesPatterns(lower, [
      'what date', 'current date', 'what day', 'today\'s date',
      'what is today', 'what\'s today'
    ])) {
      return VTAIntent(type: VTAIntentType.askDate, rawText: text);
    }

    // Plan day
    if (_matchesPatterns(lower, [
      'plan my day', 'plan the day', 'daily plan', 'schedule for today',
      'what\'s my schedule', 'my tasks today', 'today\'s plan'
    ])) {
      return VTAIntent(type: VTAIntentType.planDay, rawText: text);
    }

    // Take note
    if (_matchesPatterns(lower, [
      'take a note', 'note this', 'remember this', 'save this',
      'make a note', 'write down', 'jot down', 'note:'
    ])) {
      final content = _extractAfterKeywords(text, [
        'take a note', 'note this', 'remember this', 'save this',
        'make a note', 'write down', 'jot down', 'note:'
      ]);
      return VTAIntent(
        type: VTAIntentType.takeNote,
        rawText: text,
        entities: {'content': content},
      );
    }

    // Write email
    if (_matchesPatterns(lower, [
      'write an email', 'compose email', 'send email', 'email to',
      'draft an email', 'write email', 'new email'
    ])) {
      final content = _extractAfterKeywords(text, [
        'write an email', 'compose email', 'send email', 'email to',
        'draft an email', 'write email', 'new email', 'saying', 'that says'
      ]);
      return VTAIntent(
        type: VTAIntentType.writeEmail,
        rawText: text,
        entities: {'content': content},
      );
    }

    // Set reminder
    if (_matchesPatterns(lower, [
      'remind me', 'set a reminder', 'add reminder', 'create reminder',
      'set reminder', 'add a task', 'create task', 'new task'
    ])) {
      final content = _extractAfterKeywords(text, [
        'remind me to', 'remind me', 'set a reminder to', 'set a reminder',
        'add reminder', 'create reminder', 'set reminder', 'add a task',
        'create task', 'new task'
      ]);
      return VTAIntent(
        type: VTAIntentType.setReminder,
        rawText: text,
        entities: {'content': content},
      );
    }

    // List tasks
    if (_matchesPatterns(lower, [
      'list my tasks', 'show my tasks', 'what are my tasks',
      'my reminders', 'show reminders', 'pending tasks'
    ])) {
      return VTAIntent(type: VTAIntentType.listTasks, rawText: text);
    }

    // Ideate
    if (_matchesPatterns(lower, [
      'i have an idea', 'new idea', 'brainstorm', 'ideate',
      'idea:', 'thinking about', 'what if we'
    ])) {
      final content = _extractAfterKeywords(text, [
        'i have an idea', 'new idea', 'brainstorm', 'ideate',
        'idea:', 'thinking about', 'what if we'
      ]);
      return VTAIntent(
        type: VTAIntentType.ideate,
        rawText: text,
        entities: {'content': content},
      );
    }

    return VTAIntent(type: VTAIntentType.unknown, rawText: text);
  }

  bool _matchesPatterns(String text, List<String> patterns) {
    return patterns.any((p) => text.contains(p));
  }

  String _extractAfterKeywords(String text, List<String> keywords) {
    String result = text;
    for (final keyword in keywords) {
      final lower = text.toLowerCase();
      final index = lower.indexOf(keyword.toLowerCase());
      if (index != -1) {
        result = text.substring(index + keyword.length).trim();
        break;
      }
    }
    // Clean up common filler words at the start
    result = result.replaceFirst(RegExp(r'^(that |to |about |for )', caseSensitive: false), '');
    return result.trim();
  }

  /// Execute the classified intent
  Future<String> _executeIntent(VTAIntent intent) async {
    switch (intent.type) {
      case VTAIntentType.askTime:
        return _handleAskTime();
      
      case VTAIntentType.askDate:
        return _handleAskDate();
      
      case VTAIntentType.planDay:
        return await _handlePlanDay();
      
      case VTAIntentType.takeNote:
        return await _handleTakeNote(intent.entities['content'] ?? intent.rawText);
      
      case VTAIntentType.writeEmail:
        return await _handleWriteEmail(intent.entities['content'] ?? intent.rawText);
      
      case VTAIntentType.setReminder:
        return await _handleSetReminder(intent.entities['content'] ?? intent.rawText);
      
      case VTAIntentType.listTasks:
        return await _handleListTasks();
      
      case VTAIntentType.ideate:
        return await _handleIdeate(intent.entities['content'] ?? intent.rawText);
      
      case VTAIntentType.unknown:
        return _handleUnknown(intent.rawText);
    }
  }

  String _handleAskTime() {
    final now = DateTime.now();
    final formatter = DateFormat('h:mm a');
    return 'The current time is ${formatter.format(now)}.';
  }

  String _handleAskDate() {
    final now = DateTime.now();
    final formatter = DateFormat('EEEE, MMMM d, yyyy');
    return 'Today is ${formatter.format(now)}.';
  }

  Future<String> _handlePlanDay() async {
    final tasks = await getTasks(includeCompleted: false);
    
    if (tasks.isEmpty) {
      return 'You have no tasks scheduled for today. Would you like to add some?';
    }

    final highPriority = tasks.where((t) => t.priority == TaskPriority.high).length;
    final medPriority = tasks.where((t) => t.priority == TaskPriority.medium).length;
    final lowPriority = tasks.where((t) => t.priority == TaskPriority.low).length;

    final buffer = StringBuffer();
    buffer.write('You have ${tasks.length} task${tasks.length == 1 ? '' : 's'} today. ');
    
    if (highPriority > 0) {
      buffer.write('$highPriority high priority. ');
    }
    if (medPriority > 0) {
      buffer.write('$medPriority medium priority. ');
    }
    if (lowPriority > 0) {
      buffer.write('$lowPriority low priority. ');
    }

    buffer.write('Your top tasks are: ');
    final topTasks = tasks.take(3).map((t) => t.title).join(', ');
    buffer.write(topTasks);
    buffer.write('.');

    return buffer.toString();
  }

  Future<String> _handleTakeNote(String content) async {
    if (content.isEmpty) {
      return 'What would you like me to note down?';
    }

    final note = VTANote(
      id: _uuid.v4(),
      content: content,
      createdAt: DateTime.now(),
    );

    await saveNote(note);
    return 'Got it! I\'ve saved your note: "$content"';
  }

  Future<String> _handleWriteEmail(String content) async {
    if (content.isEmpty) {
      return 'What would you like the email to say?';
    }

    final draft = VTAEmailDraft(
      id: _uuid.v4(),
      body: content,
      createdAt: DateTime.now(),
    );

    await saveEmailDraft(draft);
    return 'I\'ve drafted your email. Would you like me to open it in your email app?';
  }

  Future<String> _handleSetReminder(String content) async {
    if (content.isEmpty) {
      return 'What would you like me to remind you about?';
    }

    final task = VTATask(
      id: _uuid.v4(),
      title: content,
      createdAt: DateTime.now(),
      priority: TaskPriority.medium,
    );

    await saveTask(task);
    return 'Done! I\'ve added "$content" to your tasks.';
  }

  Future<String> _handleListTasks() async {
    final tasks = await getTasks(includeCompleted: false);
    
    if (tasks.isEmpty) {
      return 'You have no pending tasks. Great job!';
    }

    final taskList = tasks.take(5).map((t) => t.title).join(', ');
    return 'You have ${tasks.length} pending task${tasks.length == 1 ? '' : 's'}. Here are the top ones: $taskList.';
  }

  Future<String> _handleIdeate(String content) async {
    if (content.isEmpty) {
      return 'Tell me about your idea!';
    }

    final note = VTANote(
      id: _uuid.v4(),
      content: content,
      title: 'Idea',
      tags: ['idea', 'brainstorm'],
      createdAt: DateTime.now(),
    );

    await saveNote(note);
    return 'Great idea! I\'ve captured it for you. You can review it in your notes anytime.';
  }

  String _handleUnknown(String text) {
    return 'I\'m not sure how to help with that. You can ask me to take notes, set reminders, plan your day, write emails, or tell you the time.';
  }

  /// Speak text using TTS
  Future<void> speak(String text) async {
    _isSpeaking = true;
    notifyListeners();
    await _tts.speak(text);
  }

  /// Stop speaking
  Future<void> stopSpeaking() async {
    await _tts.stop();
    _isSpeaking = false;
    notifyListeners();
  }

  // Database operations
  Future<void> saveTask(VTATask task) async {
    if (_db == null) return;
    await _db!.insert('vta_tasks', task.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }

  Future<List<VTATask>> getTasks({bool includeCompleted = true}) async {
    if (_db == null) return [];
    
    String? where;
    if (!includeCompleted) {
      where = 'isCompleted = 0';
    }
    
    final results = await _db!.query('vta_tasks',
        where: where, orderBy: 'priority DESC, createdAt DESC');
    return results.map((r) => VTATask.fromJson(r)).toList();
  }

  Future<void> completeTask(String taskId) async {
    if (_db == null) return;
    await _db!.update('vta_tasks', {'isCompleted': 1},
        where: 'id = ?', whereArgs: [taskId]);
    notifyListeners();
  }

  Future<void> deleteTask(String taskId) async {
    if (_db == null) return;
    await _db!.delete('vta_tasks', where: 'id = ?', whereArgs: [taskId]);
    notifyListeners();
  }

  Future<void> saveNote(VTANote note) async {
    if (_db == null) return;
    final json = note.toJson();
    json['tags'] = note.tags.join(',');
    await _db!.insert('vta_notes', json,
        conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }

  Future<List<VTANote>> getNotes() async {
    if (_db == null) return [];
    final results = await _db!.query('vta_notes', orderBy: 'isPinned DESC, createdAt DESC');
    return results.map((r) => VTANote.fromJson(r)).toList();
  }

  Future<void> deleteNote(String noteId) async {
    if (_db == null) return;
    await _db!.delete('vta_notes', where: 'id = ?', whereArgs: [noteId]);
    notifyListeners();
  }

  Future<void> saveEmailDraft(VTAEmailDraft draft) async {
    if (_db == null) return;
    final json = draft.toJson();
    json['toAddress'] = draft.to;
    await _db!.insert('vta_email_drafts', json,
        conflictAlgorithm: ConflictAlgorithm.replace);
    notifyListeners();
  }

  Future<List<VTAEmailDraft>> getEmailDrafts() async {
    if (_db == null) return [];
    final results = await _db!.query('vta_email_drafts',
        where: 'isSent = 0', orderBy: 'createdAt DESC');
    return results.map((r) => VTAEmailDraft.fromJson(r)).toList();
  }

  Future<void> openEmailDraft(VTAEmailDraft draft) async {
    final uri = draft.toMailtoUri();
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
      // Mark as sent
      if (_db != null) {
        await _db!.update('vta_email_drafts', {'isSent': 1},
            where: 'id = ?', whereArgs: [draft.id]);
      }
    }
  }

  /// Clear conversation history
  void clearConversation() {
    _startNewConversation();
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }
}
