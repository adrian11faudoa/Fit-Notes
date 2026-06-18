// lib/features/subscription/presentation/pages/subscription_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/providers/subscription_provider.dart';

class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(subscriptionProvider);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppTheme.textSecondary),
          onPressed: () => context.pop(),
        ),
        title: const Text('UPGRADE TO PRO',
            style: TextStyle(fontFamily: 'BebasNeue', fontSize: 22, letterSpacing: 1.5)),
        centerTitle: true,
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
          : _SubscriptionContent(state: state),
    );
  }
}

class _SubscriptionContent extends ConsumerWidget {
  final SubscriptionState state;
  const _SubscriptionContent({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.isPremium) {
      return _AlreadyPremium(tier: state.tier, expiresAt: state.expiresAt);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Hero
        _HeroSection(),

        const SizedBox(height: 24),

        // Features list
        _FeatureList(),

        const SizedBox(height: 24),

        // Pricing packages
        if (state.availablePackages.isNotEmpty) ...[
          const Text('CHOOSE YOUR PLAN',
              style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600,
                letterSpacing: 1.2, color: AppTheme.textSecondary,
              )),
          const SizedBox(height: 12),
          ...state.availablePackages.map((pkg) => _PricingCard(package: pkg)),
        ] else
          _PricingFallback(),

        const SizedBox(height: 16),

        // Restore
        Center(
          child: TextButton(
            onPressed: () async {
              final restored = await ref.read(subscriptionProvider.notifier).restorePurchases();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(restored ? '✅ Purchases restored!' : 'No purchases found.'),
                    backgroundColor: restored ? AppTheme.green : AppTheme.surface2,
                  ),
                );
              }
            },
            child: const Text('Restore Purchases',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          ),
        ),

        const SizedBox(height: 8),

        // Legal
        const Text(
          'Subscriptions auto-renew unless cancelled 24 hours before the renewal date. '
          'Manage in your App Store / Play Store account settings.',
          style: TextStyle(fontSize: 10, color: AppTheme.textTertiary, height: 1.5),
          textAlign: TextAlign.center,
        ),

        if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(state.error!,
                style: const TextStyle(color: AppTheme.accentRed, fontSize: 13),
                textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

class _HeroSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppTheme.accentPurple,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Center(child: Text('⚡', style: TextStyle(fontSize: 36))),
        ),
        const SizedBox(height: 16),
        const Text(
          'UNLOCK FITFORGE PRO',
          style: TextStyle(
            fontFamily: 'BebasNeue', fontSize: 30, letterSpacing: 2, color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Train smarter. Track everything. No limits.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _FeatureList extends StatelessWidget {
  static const _features = [
    ('🚫', 'Remove all ads', true),
    ('☁️', 'Unlimited cloud backup & sync', true),
    ('🤖', 'AI workout recommendations', true),
    ('📊', 'Advanced analytics & insights', true),
    ('📤', 'Export data to CSV/JSON', true),
    ('🎨', 'Exclusive dark & light themes', true),
    ('💾', 'Offline workout history (unlimited)', true),
    ('🔥', 'Plateau detection & auto-deload', true),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        children: _features.map((f) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Text(f.$1, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 12),
              Expanded(child: Text(f.$2,
                  style: const TextStyle(fontSize: 14, color: AppTheme.textPrimary))),
              Icon(Icons.check_circle, size: 18, color: AppTheme.green),
            ],
          ),
        )).toList(),
      ),
    );
  }
}

class _PricingCard extends ConsumerWidget {
  final Package package;
  const _PricingCard({required this.package});

  bool get _isYearly => package.packageType == PackageType.annual;
  bool get _isLifetime => package.packageType == PackageType.lifetime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPopular = _isYearly;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isPopular
            ? AppTheme.accentPurple.withOpacity(0.1)
            : AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isPopular ? AppTheme.accentPurple : AppTheme.border,
          width: isPopular ? 1.5 : 0.5,
        ),
      ),
      child: InkWell(
        onTap: () async {
          final success = await ref.read(subscriptionProvider.notifier).purchase(package);
          if (success && context.mounted) context.pop();
        },
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          package.storeProduct.title.replaceAll(RegExp(r'\s*\(.*\)'), ''),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                        if (isPopular) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.accent,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('BEST VALUE',
                                style: TextStyle(
                                  fontSize: 9, fontWeight: FontWeight.w700,
                                  color: AppTheme.bg, letterSpacing: 0.5,
                                )),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isLifetime
                          ? 'Pay once, keep forever'
                          : _isYearly
                              ? 'Billed annually · Save ~40%'
                              : 'Billed monthly · Cancel anytime',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    package.storeProduct.priceString,
                    style: TextStyle(
                      fontFamily: 'BebasNeue',
                      fontSize: 22,
                      letterSpacing: 0.5,
                      color: isPopular ? AppTheme.accent : AppTheme.textPrimary,
                    ),
                  ),
                  if (!_isLifetime)
                    Text(
                      _isYearly ? '/year' : '/mo',
                      style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PricingFallback extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: const Column(
        children: [
          Text('💰', style: TextStyle(fontSize: 40)),
          SizedBox(height: 12),
          Text('Pro Monthly — \$4.99/mo', style: TextStyle(fontWeight: FontWeight.w600)),
          Text('Pro Yearly — \$34.99/yr', style: TextStyle(color: AppTheme.textSecondary)),
          Text('Lifetime — \$79.99 one-time', style: TextStyle(color: AppTheme.textSecondary)),
          SizedBox(height: 8),
          Text('Connect to App Store / Play Store to purchase.',
              style: TextStyle(fontSize: 12, color: AppTheme.textTertiary),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _AlreadyPremium extends StatelessWidget {
  final SubscriptionTier tier;
  final DateTime? expiresAt;
  const _AlreadyPremium({required this.tier, this.expiresAt});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('⚡', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 20),
            Text(
              'YOU\'RE ON ${tier.displayName.toUpperCase()}',
              style: const TextStyle(
                fontFamily: 'BebasNeue', fontSize: 28, letterSpacing: 1.5,
                color: AppTheme.accent,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (expiresAt != null && tier != SubscriptionTier.lifetime)
              Text(
                'Renews ${expiresAt!.day}/${expiresAt!.month}/${expiresAt!.year}',
                style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
              )
            else if (tier == SubscriptionTier.lifetime)
              const Text('You have lifetime access 🎉',
                  style: TextStyle(fontSize: 14, color: AppTheme.green)),
            const SizedBox(height: 32),
            OutlinedButton(
              onPressed: () => context.pop(),
              child: const Text('Back to Training'),
            ),
          ],
        ),
      ),
    );
  }
}
