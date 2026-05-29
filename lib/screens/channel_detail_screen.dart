import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/channel.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/services/channel_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class ChannelDetailScreen extends StatefulWidget {
  final Channel channel;

  const ChannelDetailScreen({super.key, required this.channel});

  @override
  State<ChannelDetailScreen> createState() => _ChannelDetailScreenState();
}

class _ChannelDetailScreenState extends State<ChannelDetailScreen> {
  bool _isSubscribed = false;
  bool _isLoading = false;
  final _inviteCodeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkSubscription();
  }

  @override
  void dispose() {
    _inviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _checkSubscription() async {
    // For now, assume subscribed if we have the channel in local cache
    // In production, this would check the server
    if (mounted) {
      setState(() => _isSubscribed = false);
    }
  }

  Future<void> _toggleSubscription() async {
    if (_isLoading) return;
    
    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();

    try {
      final channelService = Provider.of<ChannelService>(context, listen: false);
      
      if (_isSubscribed) {
        await channelService.unsubscribe(widget.channel.id);
        setState(() => _isSubscribed = false);
        _showSnackBar('Unsubscribed from ${widget.channel.name}');
      } else {
        if (widget.channel.isPrivate) {
          _showInviteCodeDialog();
        } else {
          await channelService.subscribe(widget.channel.id);
          setState(() => _isSubscribed = true);
          _showSnackBar('Subscribed to ${widget.channel.name}');
        }
      }
    } catch (e) {
      _showSnackBar('Error: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showInviteCodeDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Invite Code'),
        content: TextField(
          controller: _inviteCodeController,
          decoration: const InputDecoration(
            hintText: 'Invite code',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _subscribeWithCode(_inviteCodeController.text);
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  Future<void> _subscribeWithCode(String code) async {
    if (code.isEmpty) return;
    
    setState(() => _isLoading = true);
    
    try {
      final channelService = Provider.of<ChannelService>(context, listen: false);
      await channelService.subscribe(widget.channel.id, inviteCode: code);
      setState(() => _isSubscribed = true);
      _showSnackBar('Subscribed to ${widget.channel.name}');
    } catch (e) {
      _showSnackBar('Invalid invite code');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(child: _buildFeed()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
              ),
              const Spacer(),
              if (widget.channel.ownerId == 'current_user_id') // TODO: Get actual user ID
                IconButton(
                  onPressed: _showChannelSettings,
                  icon: const Icon(Icons.settings),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                child: Text(
                  widget.channel.name[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.channel.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textHigh,
                            ),
                          ),
                        ),
                        if (widget.channel.isPrivate) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.lock, size: 18, color: AppTheme.textLow),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.channel.subscriberCount} subscribers',
                      style: const TextStyle(color: AppTheme.textLow),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.channel.description != null) ...[
            const SizedBox(height: 16),
            Text(
              widget.channel.description!,
              style: const TextStyle(color: AppTheme.textMed, height: 1.4),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _toggleSubscription,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isSubscribed ? Colors.grey[200] : AppTheme.primary,
                    foregroundColor: _isSubscribed ? AppTheme.textHigh : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isSubscribed ? 'Unsubscribe' : 'Subscribe'),
                ),
              ),
              if (_isSubscribed) ...[
                const SizedBox(width: 12),
                IconButton(
                  onPressed: _postToChannel,
                  icon: const Icon(Icons.mic),
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                    foregroundColor: AppTheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeed() {
    if (!_isSubscribed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 64, color: Colors.grey[300]),
              const SizedBox(height: 16),
              const Text(
                'Subscribe to View',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textHigh,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Subscribe to this channel to see its content.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textLow),
              ),
            ],
          ),
        ),
      );
    }

    return Consumer<ChannelService>(
      builder: (context, channelService, _) {
        return StreamBuilder<List<TapMessage>>(
          stream: channelService.getChannelFeed(widget.channel.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final taps = snapshot.data ?? [];

            if (taps.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(48),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.podcasts, size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      const Text(
                        'No Taps Yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textHigh,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Be the first to post to this channel!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textLow),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: taps.length,
              itemBuilder: (context, index) => _buildTapCard(taps[index]),
            );
          },
        );
      },
    );
  }

  Widget _buildTapCard(TapMessage tap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                  child: Text(
                    tap.senderName[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tap.senderName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textHigh,
                        ),
                      ),
                      Text(
                        _formatTime(tap.createdAt),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _playTap(tap),
                  icon: const Icon(Icons.play_circle_filled),
                  color: AppTheme.primary,
                ),
              ],
            ),
            if (tap.text.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                tap.text,
                style: const TextStyle(color: AppTheme.textMed),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  void _playTap(TapMessage tap) {
    HapticFeedback.lightImpact();
    // TODO: Implement tap playback
  }

  void _postToChannel() {
    HapticFeedback.mediumImpact();
    // TODO: Navigate to post screen
  }

  void _showChannelSettings() {
    HapticFeedback.lightImpact();
    // TODO: Show channel settings
  }
}
