import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/subscription.dart';
import 'package:voicetap/services/subscription_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _isYearly = true;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Consumer<SubscriptionService>(
            builder: (context, subscriptionService, _) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 24),
                    _buildCurrentPlan(subscriptionService),
                    const SizedBox(height: 32),
                    if (!subscriptionService.isPremium) ...[
                      _buildPricingToggle(),
                      const SizedBox(height: 24),
                      _buildPremiumCard(subscriptionService),
                      const SizedBox(height: 16),
                      _buildEnterpriseCard(),
                    ],
                    const SizedBox(height: 32),
                    _buildFeatureComparison(),
                    const SizedBox(height: 24),
                    if (subscriptionService.isPremium)
                      _buildManageSubscription(subscriptionService),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'VOICETAP PREMIUM',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppTheme.textHigh,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Unlock the full VoiceTap experience',
          style: TextStyle(color: AppTheme.textLow, fontSize: 16),
        ),
      ],
    );
  }

  Widget _buildCurrentPlan(SubscriptionService service) {
    final tier = service.currentTier;
    
    return GlassContainer(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _getTierColor(tier).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _getTierIcon(tier),
              color: _getTierColor(tier),
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current Plan: ${tier.displayName}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textHigh,
                  ),
                ),
                if (service.isTrialActive && service.trialEndsAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Trial ends ${_formatDate(service.trialEndsAt!)}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.orange[700],
                    ),
                  ),
                ] else if (service.expiresAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Renews ${_formatDate(service.expiresAt!)}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textLow,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingToggle() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildToggleButton('Monthly', !_isYearly, () => setState(() => _isYearly = false)),
            _buildToggleButton('Yearly (Save 33%)', _isYearly, () => setState(() => _isYearly = true)),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.textMed,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumCard(SubscriptionService service) {
    final price = _isYearly ? '\$39.99/year' : '\$4.99/month';
    
    return GlassContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.purple[400]!, Colors.blue[400]!],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'PREMIUM',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                price,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textHigh,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildFeatureItem(Icons.block, 'Ad-free experience'),
          _buildFeatureItem(Icons.schedule, 'Extended tap expiration (72h)'),
          _buildFeatureItem(Icons.podcasts, 'Unlimited channel subscriptions'),
          _buildFeatureItem(Icons.record_voice_over, 'Priority voice processing'),
          _buildFeatureItem(Icons.support_agent, 'Priority support'),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => _subscribe(service, SubscriptionTier.premium),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Start 7-Day Free Trial'),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Cancel anytime. No commitment.',
              style: TextStyle(color: AppTheme.textLow, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseCard() {
    return GlassContainer(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber[700],
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'ENTERPRISE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              const Text(
                'Custom',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textHigh,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildFeatureItem(Icons.api, 'API access for bulk messaging'),
          _buildFeatureItem(Icons.analytics, 'Advanced analytics dashboard'),
          _buildFeatureItem(Icons.people, 'Team management'),
          _buildFeatureItem(Icons.webhook, 'Webhook integrations'),
          _buildFeatureItem(Icons.headset_mic, 'Dedicated support'),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _contactSales,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.amber[700],
                side: BorderSide(color: Colors.amber[700]!),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Contact Sales'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppTheme.textMed),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureComparison() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'COMPARE PLANS',
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
          ),
        ),
        const SizedBox(height: 16),
        GlassContainer(
          padding: const EdgeInsets.all(16),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(1),
              2: FlexColumnWidth(1),
            },
            children: [
              _buildTableHeader(),
              _buildTableRow('Tap expiration', '24h', '72h'),
              _buildTableRow('Channel subscriptions', '5', 'Unlimited'),
              _buildTableRow('Voice reactions', '✓', '✓'),
              _buildTableRow('Transcription', '✓', '✓'),
              _buildTableRow('Ad-free', '✗', '✓'),
              _buildTableRow('Priority processing', '✗', '✓'),
            ],
          ),
        ),
      ],
    );
  }

  TableRow _buildTableHeader() {
    return TableRow(
      children: [
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Feature', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('Free', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[600])),
        ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Premium', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary)),
        ),
      ],
    );
  }

  TableRow _buildTableRow(String feature, String free, String premium) {
    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(feature, style: const TextStyle(color: AppTheme.textMed)),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(free, style: TextStyle(color: Colors.grey[600])),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(premium, style: const TextStyle(color: AppTheme.primary)),
        ),
      ],
    );
  }

  Widget _buildManageSubscription(SubscriptionService service) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'MANAGE SUBSCRIPTION',
          style: TextStyle(
            color: AppTheme.primary,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
          ),
        ),
        const SizedBox(height: 16),
        GlassContainer(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.restore, color: AppTheme.primary),
                title: const Text('Restore Purchases'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _restorePurchases(service),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.cancel, color: Colors.red[400]),
                title: const Text('Cancel Subscription'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _cancelSubscription(service),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getTierColor(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.free:
        return Colors.grey;
      case SubscriptionTier.premium:
        return Colors.purple;
      case SubscriptionTier.enterprise:
        return Colors.amber[700]!;
    }
  }

  IconData _getTierIcon(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.free:
        return Icons.person;
      case SubscriptionTier.premium:
        return Icons.star;
      case SubscriptionTier.enterprise:
        return Icons.business;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}/${date.year}';
  }

  Future<void> _subscribe(SubscriptionService service, SubscriptionTier tier) async {
    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();

    try {
      final plan = _isYearly ? SubscriptionPlan.premiumAnnual : SubscriptionPlan.premiumMonthly;
      await service.purchaseSubscription(plan);
      
      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Welcome to VoiceTap Premium!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _restorePurchases(SubscriptionService service) async {
    HapticFeedback.lightImpact();
    
    try {
      await service.restorePurchases();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Purchases restored')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _cancelSubscription(SubscriptionService service) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Subscription?'),
        content: const Text(
          'You will lose access to premium features at the end of your billing period.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Subscription'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await service.cancelSubscription();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Subscription cancelled')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: ${e.toString()}')),
          );
        }
      }
    }
  }

  void _contactSales() {
    HapticFeedback.lightImpact();
    // TODO: Open contact form or email
  }
}
