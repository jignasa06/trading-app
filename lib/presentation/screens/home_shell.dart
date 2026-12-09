import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/market_feed.dart';
import '../../../data/stores/portfolio_store.dart';
import '../../../data/stores/watchlist_store.dart';
import '../../../domain/models/feed_speed.dart';
import '../widgets/feed_speed_sheet.dart';
import 'holdings/holdings_screen.dart';
import 'market/market_overview_screen.dart';
import 'orders/orders_screen.dart';
import 'watchlist/watchlist_screen.dart';

/// Main navigation shell hosting Watchlist, Market, Holdings, and Orders tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.marketFeed,
    required this.watchlistStore,
    required this.portfolioStore,
  });

  final MarketFeed marketFeed;
  final WatchlistStore watchlistStore;
  final PortfolioStore portfolioStore;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const List<String> _titles = [
    'Watchlists',
    'Live Market',
    'Holdings',
    'Orders',
  ];

  void _goToMarket() => setState(() => _selectedIndex = 1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.4),
                ),
              ),
              child: const Text(
                '021',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accent,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _titles[_selectedIndex],
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          AnimatedBuilder(
            animation: widget.portfolioStore,
            builder: (context, _) {
              return Container(
                margin: const EdgeInsets.only(right: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.portfolioStore.walletBalance.formatCompact(),
                      style: AppTheme.tabularNumber.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          ValueListenableBuilder<FeedSpeed>(
            valueListenable: widget.marketFeed.speedListenable,
            builder: (context, speed, _) {
              final isPaused = speed == FeedSpeed.paused;
              final isStress =
                  speed == FeedSpeed.stress || speed == FeedSpeed.extreme;
              final badgeColor = isPaused
                  ? AppColors.textMuted
                  : (isStress ? AppColors.warning : AppColors.positive);

              return IconButton(
                tooltip: 'Market Feed Speed (${speed.label})',
                onPressed: () => FeedSpeedSheet.show(
                  context,
                  marketFeed: widget.marketFeed,
                  portfolioStore: widget.portfolioStore,
                ),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.bolt_rounded, size: 22),
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          WatchlistScreen(
            watchlistStore: widget.watchlistStore,
            marketFeed: widget.marketFeed,
            portfolioStore: widget.portfolioStore,
          ),
          MarketOverviewScreen(
            marketFeed: widget.marketFeed,
            portfolioStore: widget.portfolioStore,
          ),
          HoldingsScreen(
            portfolioStore: widget.portfolioStore,
            marketFeed: widget.marketFeed,
            onExploreMarket: _goToMarket,
          ),
          OrdersScreen(
            portfolioStore: widget.portfolioStore,
            onBrowseMarket: _goToMarket,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: 'Watchlist',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_rounded),
            selectedIcon: Icon(Icons.show_chart_rounded),
            label: 'Market',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'Holdings',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Orders',
          ),
        ],
      ),
    );
  }
}
