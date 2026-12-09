import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/services/market_feed.dart';
import '../../data/stores/portfolio_store.dart';
import '../../domain/models/feed_speed.dart';

/// Bottom sheet to tune the mock market-data feed tick rate (including stress mode)
/// and reset demo prices or wallet balance.
class FeedSpeedSheet extends StatelessWidget {
  const FeedSpeedSheet({
    super.key,
    required this.marketFeed,
    required this.portfolioStore,
  });

  final MarketFeed marketFeed;
  final PortfolioStore portfolioStore;

  static Future<void> show(
    BuildContext context, {
    required MarketFeed marketFeed,
    required PortfolioStore portfolioStore,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FeedSpeedSheet(
        marketFeed: marketFeed,
        portfolioStore: portfolioStore,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: ValueListenableBuilder<FeedSpeed>(
          valueListenable: marketFeed.speedListenable,
          builder: (context, currentSpeed, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Market Feed Tick Rate',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Single mock feed driving Watchlist, Market, Trade Ticket & Holdings.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                for (final speed in FeedSpeed.values)
                  _SpeedOptionTile(
                    speed: speed,
                    selected: speed == currentSpeed,
                    onTap: () => marketFeed.setSpeed(speed),
                  ),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          marketFeed.resetPrices();
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Reset Prices'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.warning,
                        ),
                        onPressed: () async {
                          await portfolioStore.resetDemoAccount();
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Account reset to ₹5,00,000.00 balance.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.account_balance_wallet_outlined,
                            size: 18),
                        label: const Text('Reset Wallet'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SpeedOptionTile extends StatelessWidget {
  const _SpeedOptionTile({
    required this.speed,
    required this.selected,
    required this.onTap,
  });

  final FeedSpeed speed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isStress = speed == FeedSpeed.stress || speed == FeedSpeed.extreme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.14)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected ? AppColors.accent : AppColors.textMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          speed.label,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (isStress) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'STRESS TEST',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      speed.description,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
