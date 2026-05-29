import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/channel.dart';
import 'package:voicetap/services/channel_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';
import 'package:voicetap/screens/channel_detail_screen.dart';
import 'package:voicetap/screens/create_channel_screen.dart';

class ChannelScreen extends StatefulWidget {
  const ChannelScreen({super.key});

  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ChannelCategory? _selectedCategory;
  final _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildTabBar(),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildSubscribedChannels(),
                    _buildDiscoverChannels(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'create_channel_fab',
        onPressed: _createChannel,
        backgroundColor: AppTheme.primary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'CHANNELS',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _isSearching = !_isSearching),
                icon: Icon(
                  _isSearching ? Icons.close : Icons.search,
                  color: AppTheme.textMed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Subscribe to voice broadcasts',
            style: TextStyle(color: AppTheme.textLow, fontSize: 16),
          ),
          if (_isSearching) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search channels...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(16),
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        labelColor: Colors.white,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        unselectedLabelColor: AppTheme.textMed,
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        splashBorderRadius: BorderRadius.circular(12),
        tabs: const [
          Tab(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bookmark, size: 18),
                SizedBox(width: 8),
                Text('Subscribed'),
              ],
            ),
          ),
          Tab(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.explore, size: 18),
                SizedBox(width: 8),
                Text('Discover'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscribedChannels() {
    return Consumer<ChannelService>(
      builder: (context, channelService, _) {
        return FutureBuilder<List<Channel>>(
          future: channelService.getSubscribedChannels(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final channels = snapshot.data ?? [];
            
            if (channels.isEmpty) {
              return _buildEmptyState(
                icon: Icons.podcasts,
                title: 'No Subscriptions Yet',
                subtitle: 'Discover and subscribe to channels to see them here.',
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: channels.length,
              itemBuilder: (context, index) => _buildChannelCard(channels[index]),
            );
          },
        );
      },
    );
  }

  Widget _buildDiscoverChannels() {
    return Consumer<ChannelService>(
      builder: (context, channelService, _) {
        return Column(
          children: [
            _buildCategoryFilter(),
            Expanded(
              child: FutureBuilder<List<Channel>>(
                future: channelService.discoverChannels(_selectedCategory, _searchController.text.isEmpty ? null : _searchController.text),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  var channels = snapshot.data ?? [];

                  if (channels.isEmpty) {
                    return _buildEmptyState(
                      icon: Icons.explore,
                      title: 'No Channels Found',
                      subtitle: 'Try a different category or search term.',
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: channels.length,
                    itemBuilder: (context, index) => _buildChannelCard(channels[index]),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          _buildCategoryChip(null, 'All'),
          ...ChannelCategory.values.map((cat) => _buildCategoryChip(cat, cat.displayName)),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(ChannelCategory? category, String label) {
    final isSelected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _selectedCategory = category),
        selectedColor: AppTheme.primary.withValues(alpha: 0.2),
        checkmarkColor: AppTheme.primary,
      ),
    );
  }

  Widget _buildChannelCard(Channel channel) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassContainer(
        child: ListTile(
          onTap: () => _openChannel(channel),
          leading: CircleAvatar(
            backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
            child: Text(
              channel.name[0].toUpperCase(),
              style: const TextStyle(
                color: AppTheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  channel.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                  ),
                ),
              ),
              if (channel.isPrivate)
                const Icon(Icons.lock, size: 16, color: AppTheme.textLow),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (channel.description.isNotEmpty)
                Text(
                  channel.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTheme.textLow),
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.people, size: 14, color: Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    '${channel.subscriberCount} subscribers',
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Color(channel.category.colorValue).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      channel.category.displayName,
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(channel.category.colorValue),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          trailing: const Icon(Icons.chevron_right, color: AppTheme.textLow),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textHigh,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textLow),
            ),
          ],
        ),
      ),
    );
  }

  void _openChannel(Channel channel) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChannelDetailScreen(channel: channel),
      ),
    );
  }

  void _createChannel() {
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateChannelScreen()),
    );
  }
}
