import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'data/services/market_feed.dart';
import 'data/stores/portfolio_store.dart';
import 'data/stores/watchlist_store.dart';
import 'presentation/screens/home_shell.dart';

class Zero21TradingApp extends StatelessWidget {
  const Zero21TradingApp({
    super.key,
    required this.marketFeed,
    required this.watchlistStore,
    required this.portfolioStore,
  });

  final MarketFeed marketFeed;
  final WatchlistStore watchlistStore;
  final PortfolioStore portfolioStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '021 Trading',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: HomeShell(
        marketFeed: marketFeed,
        watchlistStore: watchlistStore,
        portfolioStore: portfolioStore,
      ),
    );
  }
}
