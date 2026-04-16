import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/screens/play_screen.dart';
import 'package:voicetap/services/tap_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class TapsScreen extends StatefulWidget {
  const TapsScreen({super.key});

  @override
  State<TapsScreen> createState() => _TapsScreenState();
}

class _TapsScreenState extends State<TapsScreen> {
  @override
  void initState() {
    super.initState();
    // Refresh taps when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TapService>(context, listen: false).refreshTaps();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tapService = Provider.of<TapService>(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('TAPS'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.textHigh),
            onPressed: () => tapService.refreshTaps(),
          ),
        ],
      ),
      body: DynamicAura(
        child: StreamBuilder<List<TapMessage>>(
          stream: tapService.getTaps(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppTheme.primary));
            }

            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: AppTheme.accent)));
            }

            final taps = snapshot.data ?? [];

            if (taps.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.auto_awesome_outlined, size: 64, color: AppTheme.textLow.withOpacity(0.5)),
                    const SizedBox(height: 16),
                    const Text(
                      'The silence is golden.',
                      style: TextStyle(color: AppTheme.textMed, fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'No voice taps received yet.',
                      style: TextStyle(color: AppTheme.textLow),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 120, 20, 20),
              itemCount: taps.length,
              itemBuilder: (context, index) {
                final tap = taps[index];
                return TapCard(message: tap);
              },
            );
          },
        ),
      ),
    );
  }
}

class TapCard extends StatefulWidget {
  final TapMessage message;
  const TapCard({super.key, required this.message});

  @override
  State<TapCard> createState() => _TapCardState();
}

class _TapCardState extends State<TapCard> {
  late Timer _timer;
  late String _timeRemaining;

  @override
  void initState() {
    super.initState();
    _timeRemaining = _formatTimeRemaining(widget.message.expiresAt);
    _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (mounted) {
        setState(() {
          _timeRemaining = _formatTimeRemaining(widget.message.expiresAt);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatTimeRemaining(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative) return 'Expired';
    
    final hours = diff.inHours;
    final minutes = diff.inMinutes.remainder(60);
    return '${hours}h ${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final isUnread = !widget.message.isRead;

    return GlassContainer(
      margin: const EdgeInsets.only(bottom: 20),
      borderRadius: 24,
      opacity: isUnread ? 0.08 : 0.03,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        leading: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isUnread 
                ? [AppTheme.primary, AppTheme.secondary]
                : [AppTheme.surface, AppTheme.surface],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: isUnread ? [
              BoxShadow(
                color: AppTheme.primary.withOpacity(0.3),
                blurRadius: 10,
                spreadRadius: 1,
              )
            ] : [],
          ),
          child: Icon(
            Icons.person_rounded, 
            color: isUnread ? Colors.white : AppTheme.textLow,
            size: 28,
          ),
        ),
        title: Text(
          widget.message.senderName,
          style: TextStyle(
            color: isUnread ? AppTheme.textHigh : AppTheme.textMed,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.5,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Row(
            children: [
              Icon(
                Icons.timer_outlined, 
                size: 14, 
                color: isUnread ? AppTheme.accent : AppTheme.textLow,
              ),
              const SizedBox(width: 4),
              Text(
                'Expires in $_timeRemaining',
                style: TextStyle(
                  color: isUnread ? AppTheme.accent : AppTheme.textLow, 
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isUnread ? AppTheme.primary.withOpacity(0.1) : Colors.transparent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isUnread ? Icons.play_arrow_rounded : Icons.replay_rounded, 
            color: isUnread ? AppTheme.primary : AppTheme.textLow, 
            size: 32,
          ),
        ),
        onTap: () {
          Navigator.push(
            context,
            PageRouteBuilder(
              pageBuilder: (context, anim, _) => PlayScreen(message: widget.message),
              transitionsBuilder: (context, anim, _, child) => FadeTransition(opacity: anim, child: child),
              transitionDuration: const Duration(milliseconds: 500),
            ),
          );
        },
      ),
    );
  }
}
